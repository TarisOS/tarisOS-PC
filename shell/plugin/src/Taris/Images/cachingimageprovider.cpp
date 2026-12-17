// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

#include "cachingimageprovider.hpp"

#include <qfile.h>
#include <qfileinfo.h>
#include <qimage.h>
#include <qimagereader.h>
#include <qlist.h>
#include <qloggingcategory.h>
#include <qmath.h>
#include <qmutex.h>
#include <qpainter.h>
#include <qrunnable.h>
#include <qthread.h>
#include <qthreadpool.h>
#include <qwaitcondition.h>

#include <thread>
#include <utility>
#include <vector>

#include <webp/decode.h>

#include "imagecacher.hpp"

namespace {

Q_LOGGING_CATEGORY(lcCProv, "taris.images.cacheprovider", QtInfoMsg)

// Newest requests are the ones on screen: during a fast scroll, decoding them first
// matters more than finishing every thumbnail that already passed by. A plain
// QThreadPool is FIFO, which left the visible items queued behind stale work.
class RequestPool {
public:
    static RequestPool* instance() {
        // Never destroyed: the worker threads run for the life of the process.
        static RequestPool* pool = new RequestPool;
        return pool;
    }

    void submit(QRunnable* task) {
        const QMutexLocker locker(&m_mutex);
        m_stack.append(task);
        m_cond.wakeOne();
    }

private:
    RequestPool() {
        const int count = qMax(2, QThread::idealThreadCount() - 1);
        for (int i = 0; i < count; i++)
            m_threads.emplace_back([this] { worker(); });
    }

    void worker() {
        for (;;) {
            QRunnable* task = nullptr;
            {
                QMutexLocker locker(&m_mutex);
                while (m_stack.isEmpty())
                    m_cond.wait(&m_mutex);
                task = m_stack.takeLast();
            }
            task->run();
            if (task->autoDelete())
                delete task;
        }
    }

    QMutex m_mutex;
    QWaitCondition m_cond;
    QList<QRunnable*> m_stack;
    std::vector<std::thread> m_threads;
};

// Cache writes are pure bookkeeping and must never delay a decode.
QThreadPool* savePool() {
    static QThreadPool* pool = [] {
        auto* p = new QThreadPool;
        p->setMaxThreadCount(1);
        return p;
    }();
    return pool;
}


} // namespace

namespace taris::images {

using Qt::StringLiterals::operator""_s;

namespace {

// Qt's WebP plugin ignores QImageReader::setScaledSize, so a 2844x1600 wallpaper is
// decoded in full (82 ms measured) just to show a 280x158 thumbnail. libwebp can scale
// while decoding, so for WebP files decode straight to the size we need.
QImage decodeWebpScaled(const QString& path, const QSize& target, ImageCacher::FillMode fillMode) {
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};

    const QByteArray data = file.readAll();
    const auto* bytes = reinterpret_cast<const uint8_t*>(data.constData());

    int width = 0, height = 0;
    if (!WebPGetInfo(bytes, data.size(), &width, &height) || width <= 0 || height <= 0)
        return {};

    QSize scaled = target;
    if (fillMode != ImageCacher::FillMode::Stretch) {
        const qreal sx = qreal(target.width()) / width;
        const qreal sy = qreal(target.height()) / height;
        const qreal s = fillMode == ImageCacher::FillMode::Crop ? qMax(sx, sy) : qMin(sx, sy);
        scaled = QSize(qMax(1, qCeil(width * s)), qMax(1, qCeil(height * s)));
    }

    WebPDecoderConfig config;
    if (!WebPInitDecoderConfig(&config))
        return {};

    // MODE_BGRA is Qt's Format_ARGB32 on little-endian.
    config.output.colorspace = MODE_BGRA;
    config.options.use_scaling = 1;
    config.options.scaled_width = scaled.width();
    config.options.scaled_height = scaled.height();

    if (WebPDecode(bytes, data.size(), &config) != VP8_STATUS_OK) {
        WebPFreeDecBuffer(&config.output);
        return {};
    }

    QImage decoded(config.output.width, config.output.height, QImage::Format_ARGB32);
    const int stride = config.output.u.RGBA.stride;
    for (int y = 0; y < config.output.height; y++)
        memcpy(decoded.scanLine(y), config.output.u.RGBA.rgba + (size_t)y * stride, (size_t)config.output.width * 4);
    WebPFreeDecBuffer(&config.output);

    if (fillMode == ImageCacher::FillMode::Stretch)
        return decoded;

    QImage canvas(target, QImage::Format_ARGB32);
    canvas.fill(Qt::transparent);
    QPainter painter(&canvas);
    painter.drawImage((target.width() - decoded.width()) / 2, (target.height() - decoded.height()) / 2, decoded);
    painter.end();
    return canvas;
}

class CachingImageResponse final : public QQuickImageResponse, public QRunnable {
public:
    CachingImageResponse(QString id, const QSize& requestedSize, ImageCacher::FillMode fillMode);

    [[nodiscard]] QQuickTextureFactory* textureFactory() const override;

    [[nodiscard]] QString errorString() const override;

    void run() override;

private:
    void process();

    QString m_id;
    QSize m_requestedSize;
    ImageCacher::FillMode m_fillMode;
    QImage m_image;
    QString m_error;
};

CachingImageResponse::CachingImageResponse(QString id, const QSize& requestedSize, ImageCacher::FillMode fillMode)
    : m_id(std::move(id))
    , m_requestedSize(requestedSize)
    , m_fillMode(fillMode) {
    setAutoDelete(false);
}

QQuickTextureFactory* CachingImageResponse::textureFactory() const {
    return QQuickTextureFactory::textureFactoryForImage(m_image);
}

QString CachingImageResponse::errorString() const {
    return m_error;
}

void CachingImageResponse::run() {
    process();
    emit finished();
}

void CachingImageResponse::process() {
    QString path = QString::fromUtf8(m_id.toUtf8().percentDecoded());
    if (!path.startsWith(u'/'))
        path.prepend(u'/');

    if (!QFileInfo::exists(path)) {
        m_error = u"Source file does not exist: "_s + path;
        qCWarning(lcCProv).noquote() << m_error;
        return;
    }

    QSize size = m_requestedSize;
    const bool needsW = size.width() <= 0;
    const bool needsH = size.height() <= 0;

    // If both dimensions are missing, return the original directly
    if (needsW && needsH) {
        qCDebug(lcCProv).noquote() << "Given source size is invalid, returning original:" << path;
        m_image = QImage(path);
        if (m_image.isNull()) {
            m_error = u"Failed to decode source: "_s + path;
            qCWarning(lcCProv).noquote() << m_error;
        }
        return;
    }

    // If one dimension is missing, derive it from the source aspect ratio
    if (needsW || needsH) {
        const QImageReader sourceReader(path);
        const QSize sourceSize = sourceReader.size();
        if (!sourceSize.isValid() || sourceSize.isEmpty()) {
            m_error = u"Could not determine source size for: "_s + path;
            qCWarning(lcCProv).noquote() << m_error;
            return;
        }

        if (needsW)
            size.setWidth(qRound(size.height() * sourceSize.width() / static_cast<qreal>(sourceSize.height())));
        else
            size.setHeight(qRound(size.width() * sourceSize.height() / static_cast<qreal>(sourceSize.width())));
    }

    // Try to use cached image
    const auto cachePath = ImageCacher::cachePathFor(path, size, m_fillMode);
    if (!cachePath.isEmpty()) {
        QImageReader cacheReader(cachePath);
        if (cacheReader.canRead()) {
            m_image = cacheReader.read();
            if (!m_image.isNull())
                return;
        }
    }

    // WebP scales while decoding; Qt's plugin doesn't, and wallpapers are WebP.
    m_image = decodeWebpScaled(path, size, m_fillMode);

    if (m_image.isNull()) {
        // Any other format: decode once and scale to the thumbnail Qt will show.
        const QImage source(path);
        if (source.isNull()) {
            m_error = u"Failed to decode source: "_s + path;
            qCWarning(lcCProv).noquote() << m_error;
            return;
        }

        m_image = ImageCacher::scale(source, size, m_fillMode);
        if (m_image.isNull()) {
            m_error = u"Failed to scale source: "_s + path;
            qCWarning(lcCProv).noquote() << m_error;
            return;
        }
    }

    if (!cachePath.isEmpty()) {
        const QImage thumbnail = m_image;
        savePool()->start([thumbnail, cachePath] {
            ImageCacher::save(thumbnail, cachePath);
        });
    }
}

} // namespace

CachingImageProvider::CachingImageProvider(FillMode fillMode)
    : m_fillMode(fillMode) {}

QQuickImageResponse* CachingImageProvider::requestImageResponse(const QString& id, const QSize& requestedSize) {
    auto* const response = new CachingImageResponse(id, requestedSize, m_fillMode);
    RequestPool::instance()->submit(response);
    return response;
}

} // namespace taris::images
