// Руки в момент захвата. Отдельные прозрачные текстуры, уже в координатах
// привязки к курсору (320,30). От запястья до конца припуска 9 пикселей.
#include "mesh.h"
#include <QDir>
#include <QPainterPath>

namespace {
using Path = QPainterPath;
const QColor outline(105, 57, 51);
constexpr int aa = 5;
void line(QPainter &p, const Path &path, QColor c, double width) {
    p.strokePath(path, QPen(c, width, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
}

void palm(QPainter &p) {
    // Торцевой срез скрывается под предплечьем. Центр запястья (292,63),
    // ось предплечья (-81,109), ширина стыка 29 пикселей.
    Path a;
    a.moveTo(275.1, 61.6);
    a.lineTo(280.6, 54.2);
    a.cubicTo(283.6, 49.2, 274.9, 43.6, 277.8, 31.3);
    a.cubicTo(280, 24.2, 283.5, 20.2, 291.7, 15.6);
    a.lineTo(307.6, 15.1);
    a.quadTo(318.6, 16.8, 318.9, 28.1);
    a.cubicTo(320.7, 39.4, 317.7, 44.9, 316.7, 52.3);
    a.cubicTo(315.8, 59, 310.1, 63.3, 303.4, 71.9);
    a.lineTo(298.1, 79.2);
    QLinearGradient base(286, 24, 303, 68);
    base.setColorAt(0, QColor("#e9947e"));
    base.setColorAt(.28, QColor("#ffc2a9"));
    base.setColorAt(.55, QColor("#ffcfbd"));
    base.setColorAt(1, QColor("#ffd2c0"));
    p.fillPath(a, base);
    p.save();
    p.setClipPath(a);
    QLinearGradient wrist(278, 54, 304, 73);
    wrist.setColorAt(0, QColor(190, 80, 48, 120));
    wrist.setColorAt(.17, QColor(233, 94, 62, 22));
    wrist.setColorAt(.7, QColor(255, 250, 240, 0));
    wrist.setColorAt(1, QColor(244, 97, 54, 66));
    p.fillPath(a, wrist);
    QRadialGradient pad(307, 45, 17);
    pad.setColorAt(0, QColor("#ffdbc8"));
    pad.setColorAt(1, QColor(255, 207, 185, 0));
    p.fillPath(a, pad);
    QRadialGradient contact(293, 36.5, 14);
    contact.setColorAt(0, QColor(159, 58, 41, 116));
    contact.setColorAt(1, QColor(188, 61, 48, 0));
    p.fillPath(a, contact);
    p.restore();
    line(p, a, outline, .92);
    Path fold;
    fold.moveTo(299., 53.5);
    fold.quadTo(298.4, 49, 302.6, 43.1);
    fold.moveTo(291.4, 55.3);
    fold.quadTo(294.5, 57.2, 300, 57);
    line(p, fold, QColor(170, 69, 43, 45), .66);
}

// Для каждого пальца свой угол, размер и глубина сгиба к ладони.
void finger(QPainter &p, double x, double y, double width, double length, double angle) {
    p.save();
    p.translate(x, y);
    p.rotate(angle);
    p.scale(width / 11., length / 26.);
    Path f;
    f.moveTo(-5.5, 10.6);
    f.cubicTo(-5.5, 4.8, -4.7, .4, -.65, .1);
    f.cubicTo(3.7, -.4, 5.7, 2.1, 5.7, 6.8);
    f.cubicTo(6.1, 10.4, 5.7, 17.3, 4.9, 21.5);
    f.cubicTo(4., 27.5, -4.5, 27.7, -5.3, 21.8);
    f.quadTo(-6.3, 16.6, -5.5, 10.6);
    QLinearGradient skin(-5.5, 0, 5.7, 0);
    skin.setColorAt(0, QColor("#f0a28c"));
    skin.setColorAt(.23, QColor("#ffccba"));
    skin.setColorAt(.56, QColor("#ffd8c5"));
    skin.setColorAt(.89, QColor("#ffc9b6"));
    skin.setColorAt(1, QColor("#f6ad96"));
    p.fillPath(f, skin);
    QLinearGradient gi(0, 0, 0, 26);
    gi.setColorAt(0, QColor(255, 234, 219, 126));
    gi.setColorAt(.58, QColor(255, 202, 188, 0));
    gi.setColorAt(.91, QColor(227, 123, 93, 59));
    gi.setColorAt(1, QColor(172, 76, 51, 117));
    p.fillPath(f, gi);
    line(p, f, QColor(123, 61, 49, 225), .82);
    Path crease;
    crease.moveTo(-2.5, 10.5);
    crease.quadTo(-.9, 9.6, 1.6, 10.3);
    line(p, crease, QColor(189, 74, 44, 66), .67);
    Path nail;
    nail.moveTo(-2.8, 20.9);
    nail.cubicTo(-3, 15, -1.8, 13.7, .5, 13.9);
    nail.cubicTo(3.2, 14, 3.3, 17.7, 2.6, 21.5);
    nail.quadTo(-.5, 23.2, -2.8, 20.9);
    p.fillPath(nail, QColor(255, 231, 220, 139));
    line(p, nail, QColor(189, 87, 60, 58), .51);
    p.restore();
}

void thumb(QPainter &p) {
    Path t;
    t.moveTo(317.4, 47.3);
    t.cubicTo(320., 43.4, 320.9, 36.7, 318.7, 32.7);
    t.quadTo(316.7, 29.3, 311.4, 28.7);
    t.cubicTo(306.6, 27.8, 300.3, 25.7, 296.9, 26.1);
    t.cubicTo(289.5, 26.5, 289.1, 34.7, 296.4, 36.6);
    t.quadTo(300.5, 37.8, 304.1, 38.3);
    t.cubicTo(306.9, 39.5, 307.7, 43.3, 310.8, 45.5);
    QLinearGradient shade(310, 29, 307, 45);
    shade.setColorAt(0, QColor(151, 53, 31, 161));
    shade.setColorAt(.95, QColor(181, 52, 28, 0));
    p.save();
    p.translate(-1.1, 2.3);
    p.fillPath(t, shade);
    p.restore();
    QLinearGradient skin(300, 26, 297, 43);
    skin.setColorAt(0, QColor("#ffe2d0"));
    skin.setColorAt(.42, QColor("#ffd2c0"));
    skin.setColorAt(.71, QColor("#ffbea7"));
    skin.setColorAt(1, QColor("#ffd6c3"));
    p.fillPath(t, skin);
    QLinearGradient stroke(0, 38, 0, 47);
    stroke.setColorAt(0, outline);
    stroke.setColorAt(1, QColor(159, 67, 44, 0));
    p.strokePath(t, QPen(stroke, .9, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    Path rim;
    rim.moveTo(318.7, 32.7);
    rim.cubicTo(320.9, 36.7, 320., 43.4, 317.4, 47.3);
    line(p, rim, QColor(111, 58, 49, 160), .82);
    Path nail;
    nail.moveTo(295.4, 28.2);
    nail.quadTo(291.3, 31.2, 294.8, 34.1);
    nail.cubicTo(303.2, 36.9, 306.4, 28.9, 295.4, 28.2);
    p.fillPath(nail, QColor(255, 230, 217, 191));
    line(p, nail, QColor(176, 76, 50, 73), .55);
    Path fold;
    fold.moveTo(307.4, 30.3);
    fold.quadTo(309, 32.1, 308., 34.2);
    line(p, fold, QColor(195, 96, 68, 93), .56);
}
QImage grip(bool right) {
    QRect tile(267, 0, 106, 82);
    QImage image = naomi::clearImage(tile.size() * aa);
    {
        QPainter p(&image);
        p.setRenderHint(QPainter::Antialiasing);
        p.scale(aa, aa);
        p.translate(-tile.x(), 0);
        if (right) {
            p.translate(640, 0);
            p.scale(-1, 1);
        }
        palm(p);
        finger(p, 313.6, right ? 11.4 : 12.1, 11.5, 23.7, -2.4);
        finger(p, 303.4, right ? 9.9 : 8.5, 12.1, 27.1, 3.5);
        finger(p, 292.6, right ? 13.7 : 12.4, 11.5, 26.3, 5.7);
        finger(p, 283.2, right ? 20.8 : 21.7, 9.7, 20.4, 5.1);
        thumb(p);
    }
    QImage out = naomi::clearImage({640, 1080});
    QPainter p(&out);
    p.drawImage(tile.topLeft(), image.scaled(tile.size(), Qt::IgnoreAspectRatio, Qt::SmoothTransformation));
    p.end();
    return out;
}
} // namespace
int main(int argc, char **argv) {
    if (argc != 2)
        return 1;
    QDir dest(argv[1]);
    if (!dest.mkpath("."))
        return 2;
    if (!grip(false).save(dest.filePath("grip_l.png")) || !grip(true).save(dest.filePath("grip_r.png")))
        return 3;
    return 0;
}
