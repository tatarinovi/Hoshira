// Fitted views of the same headset. The front view supplies the crown,
// the three-quarter view supplies the fitted drivers, the loose cup the collar.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>

// The back of the band is occluded by the neck. Each padded end curves
// forward over a collarbone to the hinge behind the suspended cup.
void collarBand() {
    QImage band(144, 78, QImage::Format_ARGB32_Premultiplied);
    band.fill(Qt::transparent);
    QPainter p(&band);
    p.setRenderHint(QPainter::Antialiasing);
    for (int side : {-1, 1}) {
        p.save();
        p.translate(72, 0);
        p.scale(side, 1);
        QPainterPath strap;
        strap.moveTo(31, 5);
        strap.cubicTo(49, 6, 53, 23, 46, 48);
        for (const auto &[color, width] : {std::pair{"#190f20", 20}, {"#463449", 16},
                                           {"#302235", 11}}) {
            p.setPen(QPen(QColor(color), width, Qt::SolidLine, Qt::FlatCap));
            p.drawPath(strap);
        }
        p.translate(47, 36);
        p.rotate(11);
        p.setPen(QPen(QColor("#24152b"), 2));
        p.setBrush(QColor("#c594d1"));
        p.drawRoundedRect(QRectF(-9, -5, 18, 11), 2, 2);
        p.setPen(QPen(QColor("#e2c1f2"), 4));
        p.drawLine(3, 6, 3, 23);
        p.restore();
    }
    p.end();
    if (!band.save("collar-band.png")) qFatal("Cannot write collar band");
}

int main(int argc, char **argv) {
    if (argc != 3) qFatal("Usage: headset-bake headset.png output-directory");
    QImage sheet(argv[1]);
    if (sheet.size() != QSize(1536, 1024) || !QDir::setCurrent(argv[2]))
        qFatal("Expected the Street headset turnarounds and an output directory");
    sheet = sheet.convertToFormat(QImage::Format_ARGB32);
    // Remove the translucent matte outside the ink, including between the cups.
    for (int y = 0; y < sheet.height(); ++y) {
        auto line = reinterpret_cast<QRgb *>(sheet.scanLine(y));
        for (int x = 0; x < sheet.width(); ++x) {
            const auto px = line[x];
            const int a = qBound(0, (qAlpha(px) - 80) * 255 / 145, 255);
            line[x] = qRgba(qRed(px), qGreen(px), qBlue(px), a);
        }
    }
    auto cut = [&](const char *name, QSize size, QRect area, QRect target,
                   bool mirror = false, bool collar = false) {
        QImage layer(size, QImage::Format_ARGB32_Premultiplied);
        layer.fill(Qt::transparent);
        QPainter p(&layer);
        if (mirror) {
            p.translate(size.width(), 0);
            p.scale(-1, 1);
        }
        const auto part = sheet.copy(area).scaled(target.size(), Qt::IgnoreAspectRatio,
                                                  Qt::SmoothTransformation);
        p.drawImage(target.topLeft(), part);
        if (collar) {
            // The driver swivels flat onto the clavicle. Keep the inner pad
            // visible under the front plate and the light rim clear of the hood.
            const auto plate = sheet.copy(90, 760, 208, 255)
                                    .scaled(57, 77, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
            p.drawImage(3, 5, plate);
        }
        p.end();
        if (!layer.save(QString(name) + ".png")) qFatal("Cannot write headphone part");
    };
    cut("headband", {260, 200}, {46, 19, 296, 165}, {12, 0, 236, 145});
    collarBand();
    // The two projections share a pivot at (38,72) below the hinge.
    cut("cup-near", {76, 120}, {584, 140, 144, 215}, {8, 18, 60, 90});
    cut("cup-far", {76, 120}, {420, 140, 129, 210}, {12, 19, 52, 88});
    for (bool right : {false, true})
        cut(right ? "cup-right" : "cup-left", {76, 87}, {472, 756, 200, 263},
            {7, 4, 66, 79}, right, true);
}
