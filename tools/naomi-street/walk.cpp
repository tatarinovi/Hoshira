// Offline body frames only. The live head, hair and headphones stay independent.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <cmath>

#include "steps.h"
#include "uncross.h"
#include "pockets.h"

namespace {
// The two arm tracks meet with the wrists clear of the hips. The direct
// stride has its own neck trajectory and never visits the pocket posture.
void torso(QPainter &p, const uncross::Torso &edge, const pockets::Torso &back,
           steps::Path path, double t) {
    const QPointF necks[] = {{667, 249}, {486, 243}, {502.625, 249.5}};
    const double w = path.travel(t);
    const auto jaw = steps::mix(necks[path.from], necks[path.to], w)
        + QPointF(0, 12 * std::sin(std::numbers::pi * t));
    if (path.from == 1) return back.draw(p, t, w, jaw);
    // Continue the undershirt behind the waistband as the hips trail
    // the shoulders. Only the strip between the two opaque layers shows.
    const QPointF belts[] = {{600, 602}, {504, 548}, {485, 577}};
    const auto belt = steps::mix(belts[path.from], belts[path.to], w)
        + QPointF(0, 12 * std::sin(std::numbers::pi * t));
    p.save();
    p.setCompositionMode(QPainter::CompositionMode_DestinationOver);
    p.setOpacity(1 - steps::smooth((t - .84) / .16));
    p.setPen(Qt::NoPen);
    QLinearGradient lining(belt - QPointF(0, 95), belt);
    lining.setColorAt(0, QColor("#251728"));
    lining.setColorAt(1, QColor("#160d20"));
    p.setBrush(lining);
    p.drawPolygon(QPolygonF{jaw + QPointF(-97, 158), jaw + QPointF(105, 158),
                            belt + QPointF(125, 48), belt + QPointF(-104, 44)});
    p.restore();
    if (path.to == 1) return edge.draw(p, t, w, jaw);

    const auto release = [&](QPainter &painter) {
        edge.draw(painter, t, steps::smooth(t / .54), jaw, true);
    };
    const auto retreat = [&](QPainter &painter) {
        const double arms = .4 + (t - .5) * 1.2;
        back.draw(painter, arms, steps::smooth(arms) * steps::smooth((t - .47) / .25), jaw);
    };
    if (t <= .45) return release(p);
    if (t >= .55) return retreat(p);

    const QRect box(132, 130, 700, 700);
    const auto sleeves = [&](auto draw) {
        QImage layer(box.size(), QImage::Format_ARGB32_Premultiplied);
        layer.fill(Qt::transparent);
        QPainter painter(&layer);
        painter.setRenderHints(p.renderHints());
        painter.translate(-box.topLeft());
        draw(painter);
        painter.end();
        return layer;
    };
    auto body = sleeves(release);
    ink::blend(body, sleeves(retreat), steps::smooth((t - .45) / .1));
    p.drawImage(box.topLeft(), body);
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3) qFatal("Usage: walk-bake street-directory output-directory");
    const QDir street(argv[1]), output(argv[2]);
    const steps::Legs legs(street);
    const uncross::Torso uncross(street);
    const pockets::Torso pockets(street);
    // A tile covers x=[132,832), y=[130,1530) in the full-sized rig.
    constexpr int w = 224, h = 448;
    QImage tile(700, 1400, QImage::Format_ARGB32_Premultiplied);
    uncross.saveRest(output);
    struct Clip { steps::Path path; int rows; const char *name; };
    constexpr Clip routes[] = {{{0, 1}, 6, "step-out.png"}, {{1, 2}, 5, "step-in.png"},
                               {{0, 2}, 8, "step-across.png"}};
    for (const auto &[path, rows, name] : routes) {
        constexpr int columns = 10;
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
            legs.draw(p, path, t);
            p.restore();
            torso(p, uncross, pockets, path, t);
            p.end();
            atlas.drawImage(i % columns * w, i / columns * h,
                            tile.scaled(w, h, Qt::IgnoreAspectRatio, Qt::SmoothTransformation));
        }
        atlas.end();
        if (!sheet.save(output.filePath(QString::fromLatin1(name))))
            qFatal("Cannot save transition");
    }
}
