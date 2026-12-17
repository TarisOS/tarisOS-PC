// Copyright (C) 2026 George Dobreff ("Witcher") and contributors
// SPDX-License-Identifier: GPL-3.0-only

#pragma once

#include <qimage.h>
#include <qmutex.h>
#include <qobject.h>
#include <qset.h>
#include <qsize.h>
#include <qstring.h>

namespace taris::images {

class ImageCacher : public QObject {
    Q_OBJECT

public:
    enum class FillMode : quint8 {
        Crop,
        Fit,
        Stretch,
    };

    static ImageCacher* instance();

    static const QString& cacheDir();
    static QString cachePathFor(const QString& sourcePath, const QSize& size, FillMode fillMode);

    // Scale and crop/pad a decoded source to exactly what the cache stores, so the
    // provider can show a thumbnail-sized image instead of the full one.
    static QImage scale(const QImage& source, const QSize& size, FillMode fillMode);
    // Persist an already scaled thumbnail. Safe to call from the thread pool.
    static bool save(const QImage& image, const QString& cachePath);

    void schedule(const QString& sourcePath, const QSize& size, FillMode fillMode);
    void schedule(const QString& sourcePath, const QString& cachePath, const QSize& size, FillMode fillMode);

private:
    explicit ImageCacher(QObject* parent = nullptr);

    static void runJob(const QString& sourcePath, const QString& cachePath, const QSize& size, FillMode fillMode);

    QMutex m_mutex;
    QSet<QString> m_inflight;
};

} // namespace taris::images
