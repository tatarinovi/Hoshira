// Moon на том же холсте, что и голова. Плоскость чашки при взгляде
// сбоку видна целиком, при повороте к зрителю открывается амбушюр.
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <algorithm>
#include <stdexcept>

namespace {
constexpr QSize canvas(420, 1044);
const QColor ink("#170c20"), pad("#2a1a36");
constexpr int aa = 4;

QImage loadLayer(const QDir &dir, const QString &name) {
    QImage image(dir.filePath(name + ".png"));
    if (image.size() != QSize(640, 1080) || !image.hasAlphaChannel())
        throw std::runtime_error(name.toStdString());
    return image.copy(QRect(QPoint(110, 6), canvas)).convertToFormat(QImage::Format_ARGB32_Premultiplied);
}

struct Moon {
    QImage band;
    QImage neck[2], worn[2];
    explicit Moon(const QDir &dir)
        : band(loadLayer(dir, "band")), neck{loadLayer(dir, "neck_l"), loadLayer(dir, "neck_r")},
          worn{loadLayer(dir, "worn_l"), loadLayer(dir, "worn_r")} {}
};

QLinearGradient leather(double y, double height) {
    QLinearGradient g(0, y, 0, y + height);
    g.setColorAt(0, QColor("#865b96"));
    g.setColorAt(.11, QColor("#684775"));
    g.setColorAt(.38, QColor("#523962"));
    g.setColorAt(.77, QColor("#422b52"));
    g.setColorAt(1, pad);
    return g;
}

void hinge(QPainter &p, QPointF joint, double angle, double width) {
    p.save();
    p.translate(joint);
    p.rotate(angle);
    QLinearGradient g(-width / 2, 0, width / 2, 0);
    g.setColorAt(0, QColor("#563066"));
    g.setColorAt(.28, QColor("#b479c6"));
    g.setColorAt(.61, QColor("#9460a7"));
    g.setColorAt(1, QColor("#6c427f"));
    p.setPen(QPen(ink, 1.15));
    p.setBrush(g);
    p.drawRoundedRect(QRectF(-width * .39, 1, width * .78, 12), 1, 1);
    p.drawRoundedRect(QRectF(-width * .5, -6, width, 10.5), 1.3, 1.3);
    p.restore();
}

// Один и тот же оттиск с реальной чашки на шее. При повороте часть
// корпуса выходит из-за диска. Сохраняем ориентацию светлого полумесяца.
void disk(QPainter &p, const Moon &moon, QPointF center, double width, double depth, double tilt, int side) {
    p.save();
    p.translate(center);
    p.rotate(tilt);
    QRectF rim(-width / 2, -30.4, width, 60.8);
    p.setPen(QPen(ink, 1.15));
    p.setBrush(leather(-30, 61));
    if (depth) {
        p.drawEllipse(rim.translated(depth, 0));
        p.setPen(QPen(pad, .9));
        p.drawEllipse(rim.translated(depth * .58, 0));
        p.setPen(QPen(ink, 1.15));
    }
    p.setBrush(pad);
    p.drawEllipse(rim);
    QPainterPath mask;
    mask.addEllipse(rim);
    p.setClipPath(mask, Qt::IntersectClip);
    if (p.transform().determinant() < 0)
        p.scale(-1, 1);
    p.drawImage(rim, moon.neck[side], QRectF(side ? 210.1 : 153.6, 228.6, 56.4, 60.3));
    p.restore();
}

// Вид в три четверти. Дальняя ветвь уходит за голову между ушками.
// С ближней стороны видны наряду с торцом широкая лента и зажим.
void arch(QPainter &p, bool rear) {
    QPainterPath band;
    band.moveTo(151, 102);
    band.cubicTo(150, 60, 179, 37, 209, 37);
    if (rear)
        band.cubicTo(219, 37, 231, 43, 234, 46);
    else
        band.cubicTo(225, 37, 239, 42, 247, 53);
    if (rear)
        band.cubicTo(224, 47, 212, 49, 200, 53);
    else
        band.cubicTo(231, 43, 214, 42, 200, 47);
    band.cubicTo(179, 54, 169, 76, 169, 102);
    band.closeSubpath();
    p.setPen(QPen(ink, 1.2));
    p.setBrush(leather(36, 68));
    p.drawPath(band);
    QPainterPath trim;
    trim.moveTo(166, 98);
    trim.cubicTo(166, 63, 186, 41, 216, 42);
    p.setBrush(Qt::NoBrush);
    p.setPen(QPen(QColor("#b577c5"), 1.75));
    p.drawPath(trim);
    p.setPen(QPen(QColor("#e7aeef"), .7));
    p.drawPath(trim.translated(.3, 0));
    hinge(p, {160, 103}, -3, 18.5);
}

void profile(QPainter &p) {
    QPainterPath band;
    band.moveTo(194, 105);
    band.cubicTo(185, 74, 164, 49, 194, 45);
    band.quadTo(209, 44, 218, 49);
    band.cubicTo(207, 58, 214, 88, 215, 104);
    band.closeSubpath();
    p.setPen(QPen(ink, 1.25));
    p.setBrush(leather(44, 63));
    p.drawPath(band);
    QPainterPath edge;
    edge.moveTo(212, 100);
    edge.cubicTo(210, 80, 205, 59, 214, 49);
    p.setBrush(Qt::NoBrush);
    p.setPen(QPen(QColor("#936396"), 1.1));
    p.drawPath(edge);
    hinge(p, {205, 103}, -3, 21);
}

// Оголовье проходит за ближним ушком. Контуры в системе head_1…3.
void exposeEar(QPainter &p, int k) {
    QPainterPath ear;
    if (k == 1) {
        ear.moveTo(171, 29);
        ear.quadTo(189, 36, 208, 58);
        ear.quadTo(184, 69, 169, 93);
        ear.quadTo(153, 73, 171, 29);
    } else if (k == 2) {
        ear.moveTo(222, 26);
        ear.quadTo(235, 45, 227, 68);
        ear.lineTo(221, 80);
        ear.lineTo(209, 79);
        ear.lineTo(198, 94);
        ear.cubicTo(180, 76, 185, 50, 222, 26);
    } else {
        ear.moveTo(270, 28);
        ear.quadTo(280, 55, 258, 86);
        ear.quadTo(247, 65, 231, 54);
        ear.quadTo(243, 40, 270, 28);
    }
    p.save();
    p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
    p.fillPath(ear, Qt::white);
    p.restore();
}

void worn(QPainter &p, const Moon &moon, int k) {
    if (k == 0 || k == 4) {
        if (k == 4) {
            p.translate(420, 0);
            p.scale(-1, 1);
        }
        p.drawImage(0, 0, moon.band);
        for (auto &c : moon.worn)
            p.drawImage(0, 0, c);
        return;
    }
    if (k == 2) {
        profile(p);
        exposeEar(p, k);
        disk(p, moon, {205, 143}, 61, 0, 0, 0);
        return;
    }
    p.save();
    if (k == 3) {
        p.translate(420, 0);
        p.scale(-1, 1);
    }
    if (k == 1) {
        // С дальней стороны виден лишь внутренний торец за щекой.
        QPainterPath cushion;
        cushion.moveTo(279, 127);
        cushion.cubicTo(282, 145, 278, 159, 259, 175);
        cushion.cubicTo(281, 175, 294, 148, 284, 124);
        cushion.closeSubpath();
        p.setPen(QPen(ink, 1.1));
        p.setBrush(leather(118, 58));
        p.drawPath(cushion);
    }
    arch(p, k == 3);
    p.restore();
    exposeEar(p, k);
    disk(p, moon, {k == 3 ? 261. : 159., 143}, 52, k == 3 ? -9 : 9, k == 3 ? 6 : -6, k == 3);
}

void nape(QPainter &p, int k) {
    QPainterPath curve;
    if (k == 1) {
        curve.moveTo(192, 203);
        curve.cubicTo(181, 207, 183, 216, 185, 224);
        curve.lineTo(200, 221);
        curve.quadTo(194, 207, 200, 207);
    } else if (k == 2) {
        curve.moveTo(173, 200);
        curve.cubicTo(193, 201, 217, 206, 239, 222);
        curve.lineTo(231, 236);
        curve.quadTo(199, 220, 172, 219);
        curve.quadTo(168, 210, 173, 200);
    } else if (k == 3) {
        curve.moveTo(179, 207);
        curve.cubicTo(197, 202, 234, 205, 246, 217);
        curve.cubicTo(251, 221, 250, 231, 247, 233);
        curve.quadTo(223, 220, 178, 222);
        curve.quadTo(175, 214, 179, 207);
    } else {
        curve.moveTo(176, 205);
        curve.cubicTo(187, 202, 233, 202, 244, 205);
        curve.quadTo(249, 211, 244, 222);
        curve.quadTo(210, 218, 176, 222);
        curve.quadTo(171, 211, 176, 205);
    }
    curve.closeSubpath();
    p.setPen(QPen(ink, 1.15));
    p.setBrush(leather(203, 23));
    p.drawPath(curve);
    if (k >= 2) {
        // Тихий блик на скруглённой кромке обода у затылка.
        p.save();
        p.setClipPath(curve);
        p.setBrush(Qt::NoBrush);
        p.setPen(QPen(QColor(180, 126, 183, 89), .85));
        p.drawPath(curve.translated(0, 1.6));
        p.restore();
    }
}

void neck(QPainter &p, const Moon &moon, int k) {
    if (!k) {
        for (auto &c : moon.neck)
            p.drawImage(0, 0, c);
        return;
    }
    nape(p, k);
    if (k == 1) {
        p.drawImage(QRectF(235, 200, 22, 41), moon.neck[1], QRectF(231, 197, 30, 43));
        hinge(p, {193, 225}, -27, 14);
        disk(p, moon, {259, 254}, 42, -6, -6, 1);
        disk(p, moon, {208, 257}, 52, -8, -4, 0);
    } else if (k == 2) {
        hinge(p, {237, 229}, -56, 16);
        p.translate(261, 256);
        p.rotate(-30);
        p.drawImage(QRectF(-16, -30, 32, 60), moon.worn[1], QRectF(260, 109, 39, 65));
    }
}

QImage draw(const Moon &moon, bool onHead, int i) {
    const int k = std::min(i, 8 - i);
    QImage result(canvas, QImage::Format_ARGB32_Premultiplied);
    result.fill(0);
    QPainter painter(&result);
    if (!k || (onHead && k == 4)) {
        if (onHead)
            worn(painter, moon, k);
        else
            neck(painter, moon, k);
    } else {
        QImage patch(240 * aa, 310 * aa, QImage::Format_ARGB32_Premultiplied);
        patch.fill(0);
        QPainter p(&patch);
        p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        p.scale(aa, aa);
        p.translate(-90, 0);
        if (i > 4) {
            p.translate(420, 0);
            p.scale(-1, 1);
        }
        if (onHead)
            worn(p, moon, k);
        else
            neck(p, moon, k);
        p.end();
        painter.drawImage(90, 0, patch.scaled(240, 310, Qt::IgnoreAspectRatio, Qt::SmoothTransformation));
    }
    painter.end();
    return result;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 2;
    if (!QFileInfo::exists(argv[1]))
        return 1;
    const QDir out(argv[2]);
    if (!out.mkpath("."))
        return 1;
    try {
        Moon moon(QDir(out.absoluteFilePath("../headset")));
        for (int i = 0; i < 8; ++i)
            for (bool onHead : {true, false}) {
                const auto key = QString(onHead ? "worn_%1.png" : "neck_%1.png").arg(i);
                if (!draw(moon, onHead, i).save(out.filePath(key)))
                    return 1;
            }
        return 0;
    } catch (const std::exception &e) {
        qWarning("Moon: %s", e.what());
        return 1;
    }
}
