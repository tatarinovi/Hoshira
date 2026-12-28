// Offline body frames only. The live head, hair and headphones stay independent.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <cmath>

#include "steps.h"
#include "uncross.h"
#include "pockets.h"

int main(int argc, char **argv) {
    if (argc != 3) qFatal("Usage: walk-bake street-directory output-directory");
    const QDir street(argv[1]), output(argv[2]);
    const steps::Legs legs(street);
    const uncross::Torso uncross(street);
    const pockets::Torso pockets(street);
    // A tile covers x=[132,832), y=[130,1530) in the full-sized rig.
    constexpr int w = 224, h = 448;
    QImage tile(700, 1400, QImage::Format_ARGB32_Premultiplied);
    for (int pair = 0; pair < 2; ++pair) {
        // StreetStance runs the drawings at 60 Hz in either direction.
        const int columns = 10, rows = pair == 0 ? 6 : 5;
        QImage sheet(columns * w, rows * h, tile.format());
        sheet.fill(Qt::transparent);
        QPainter atlas(&sheet);
        for (int i = 0; i < columns * rows; ++i) {
            const double t = double(i) / (columns * rows - 1);
            tile.fill(Qt::transparent);
            QPainter p(&tile);
            p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
            p.translate(-132, -130);
            p.save();
            legs.draw(p, pair, t);
            p.restore();
            if (pair == 0) uncross.draw(p, t);
            else pockets.draw(p, t);
            p.end();
            atlas.drawImage(i % columns * w, i / columns * h,
                            tile.scaled(w, h, Qt::IgnoreAspectRatio, Qt::SmoothTransformation));
        }
        atlas.end();
        if (!sheet.save(output.filePath(pair == 0 ? "step-out.png" : "step-in.png")))
            qFatal("Cannot save transition");
    }
}
