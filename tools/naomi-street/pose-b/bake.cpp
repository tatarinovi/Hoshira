// Middle standing pose on stances.png. Coordinates below are local to the
// 320x960 rig at (600,0), with the sole at y=952 and the neck at (172,180).
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>

namespace {
QPainterPath shape(std::initializer_list<QPointF> points) {
    QPainterPath result;
    result.addPolygon(QPolygonF(points));
    result.closeSubpath();
    return result;
}

QImage blank() {
    QImage image(320, 960, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    return image;
}

// The outline separates the light sleeve stripe and laces from the page.
// Reconstruct alpha on the fringe rather than carrying the paper colour over.
QRgb fringe(QRgb pixel) {
    const int alpha = qBound(0, (182 - qGreen(pixel)) * 255 / 168, 255);
    return qPremultiply(qRgba(22, 12, 27, alpha));
}

QImage silhouette(const QImage &sheet) {
    auto art = sheet.copy(600, 0, 320, 960).convertToFormat(QImage::Format_ARGB32_Premultiplied);
    for (int y = 169; y < 911; ++y) {
        auto row = reinterpret_cast<QRgb *>(art.scanLine(y));
        for (int side : {1, -1}) {
            for (int x = side == 1 ? 0 : 319; x >= 0 && x < 320; x += side) {
                if (qGreen(row[x]) < 65) break;
                row[x] = fringe(row[x]);
            }
        }
        // Narrow strip of background between the tights.
        if (y >= 487 && y <= 527)
            for (int x = 135; x < 141; ++x)
                if (qGreen(row[x]) > 76) row[x] = fringe(row[x]);
    }
    return art;
}

QImage legs(const QImage &art) {
    auto result = blank();
    // The shadow below the shoes has similar values to the tights. Trace
    // the two soles explicitly, leaving both shoes on the same rigid layer.
    QPainterPath feet;
    feet.moveTo(0, 345);
    feet.lineTo(0, 911);
    feet.lineTo(107, 911);
    feet.lineTo(105, 918);
    feet.cubicTo(102, 925, 102, 934, 103, 942);
    feet.cubicTo(103, 951, 120, 953, 145, 951.5);
    feet.cubicTo(162, 951, 175, 950, 174.5, 942);
    feet.lineTo(174, 934);
    feet.cubicTo(186, 933, 196, 931, 198, 918);
    feet.lineTo(198, 911);
    feet.lineTo(320, 911);
    feet.lineTo(320, 345);
    feet.closeSubpath();

    QPainter p(&result);
    p.setRenderHint(QPainter::Antialiasing);
    // Extra cloth beneath the zip and the shirt hem allows a five pixel lift.
    p.fillPath(shape({{58, 366}, {81, 338}, {195, 338}, {218, 354}, {223, 374},
                      {221, 381}, {205, 390}, {76, 390}, {60, 376}}), QColor("#2e2034"));
    p.fillPath(shape({{114, 350}, {120, 339}, {196, 343}, {199, 365}, {125, 365}}),
               QColor("#1a111e"));
    p.setClipPath(feet);
    p.setClipPath(shape({{10, 394}, {57, 381}, {63, 370}, {82, 347}, {96, 362},
                         {110, 374}, {115, 376}, {124, 350}, {157, 356}, {183, 357},
                         {198, 354}, {200, 383}, {208, 383}, {218, 371}, {224, 383},
                         {300, 394}, {300, 960}, {10, 960}}), Qt::IntersectClip);
    p.drawImage(0, 0, art);
    p.end();
    return result;
}

QImage torso(const QImage &art) {
    auto result = blank();
    QPainter p(&result);
    p.setRenderHint(QPainter::Antialiasing);
    p.save();
    // The hands stay behind the hips. Keep the zip pulls on the jacket,
    // and the buckle, belt loops and hanging strap with the shorts.
    p.setClipPath(shape({{12, 169}, {95, 169}, {110, 171}, {132, 171}, {143, 163},
                         {152, 164}, {155, 169}, {190, 169}, {199, 162}, {208, 165},
                         {217, 170}, {234, 169}, {302, 169}, {302, 383}, {223, 381},
                         {218, 371}, {207, 381}, {200, 383}, {198, 354}, {180, 358},
                         {151, 356}, {124, 350}, {116, 376}, {105, 372}, {91, 361},
                         {81, 348}, {63, 372}, {20, 376}}));
    p.drawImage(0, 0, art);
    p.restore();

    // Complete the hood lining hidden by the old side lock. The hair and
    // face in the live rig are independent and can move away from the hood.
    QPainterPath hood;
    hood.moveTo(83, 174);
    hood.cubicTo(96, 167, 115, 166, 136, 170);
    hood.lineTo(126, 182);
    hood.quadTo(116, 177, 108, 180);
    hood.lineTo(92, 185);
    QLinearGradient rim(0, 168, 0, 180);
    rim.setColorAt(0, QColor("#1a0f21"));
    rim.setColorAt(.23, QColor("#713785"));
    rim.setColorAt(.52, QColor("#271632"));
    rim.setColorAt(1, QColor("#23162b"));
    p.fillPath(hood, rim);
    p.fillPath(shape({{109, 180}, {134, 171}, {126, 183}, {115, 182}}), QColor("#894597"));

    // Continue the shaded neck under the chin, between the two headphone cups.
    QLinearGradient neck(173, 150, 173, 176);
    neck.setColorAt(0, QColor("#b86b5d"));
    neck.setColorAt(1, QColor("#da8e7d"));
    p.fillPath(shape({{153, 147}, {188, 144}, {191, 158}, {191, 172}, {153, 172}}),
               QColor("#291321"));
    p.fillPath(shape({{155, 147}, {187, 146}, {189, 158}, {189, 172}, {173, 176},
                      {155, 172}}), neck);
    p.end();
    return result;
}

// The listening rig puts its earcups on the head. Complete the hood, straps
// and necklace behind the original cups while retaining the moon pendant.
QImage listening(const QImage &jacket) {
    auto result = jacket;
    QPainter p(&result);
    p.setRenderHint(QPainter::Antialiasing);
    const QPen ink(QColor("#21111d"), 1.4, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    p.setCompositionMode(QPainter::CompositionMode_Clear);
    p.fillRect(130, 161, 23, 12, Qt::black);
    p.fillRect(191, 161, 25, 12, Qt::black);
    p.setCompositionMode(QPainter::CompositionMode_SourceOver);
    QPainterPath lining;
    lining.moveTo(109, 182);
    lining.quadTo(127, 165, 155, 168);
    lining.lineTo(191, 168);
    lining.quadTo(215, 166, 225, 182);
    lining.lineTo(222, 197);
    lining.lineTo(123, 197);
    QLinearGradient purple(0, 168, 0, 197);
    purple.setColorAt(0, QColor("#412043"));
    purple.setColorAt(.4, QColor("#7d3d93"));
    purple.setColorAt(1, QColor("#9b5bac"));
    p.setPen(ink);
    p.setBrush(purple);
    p.drawPath(lining);

    QPainterPath shoulders;
    shoulders.moveTo(154, 161);
    shoulders.cubicTo(154, 180, 146, 176, 130, 188);
    shoulders.quadTo(120, 192, 122, 209);
    shoulders.lineTo(124, 219);
    shoulders.lineTo(136, 219);
    shoulders.lineTo(145, 231);
    shoulders.lineTo(204, 231);
    shoulders.lineTo(222, 220);
    shoulders.quadTo(229, 194, 216, 188);
    shoulders.cubicTo(201, 177, 190, 182, 190, 161);
    QLinearGradient skin(0, 161, 0, 231);
    skin.setColorAt(0, QColor("#c87c6c"));
    skin.setColorAt(.24, QColor("#d88c7a"));
    skin.setColorAt(.5, QColor("#f6c1aa"));
    skin.setColorAt(.72, QColor("#ffceb9"));
    skin.setColorAt(.87, QColor("#fcd3c3"));
    skin.setColorAt(1, QColor("#00fcd3c3"));
    p.fillPath(shoulders, skin);
    p.drawPolyline(QPolygonF{{154, 160}, {153, 171}, {150, 176}, {141, 182},
                             {129, 188}, {123, 194}, {121, 203}, {123, 218}});
    p.drawPolyline(QPolygonF{{190, 160}, {191, 170}, {195, 176}, {206, 182},
                             {216, 188}, {223, 194}, {225, 201}, {223, 217}});
    p.setBrush(QColor("#3e2c3d"));
    for (const auto &strap : {QPolygonF{{125, 224}, {131, 187}, {140, 182}, {134, 212}, {134, 225}},
                              QPolygonF{{214, 225}, {207, 183}, {215, 187}, {221, 222}}}) {
        QPainterPath path;
        path.addPolygon(strap);
        p.drawPath(path);
    }

    p.setPen(QPen(QColor("#bc7266"), 1.3, Qt::SolidLine, Qt::RoundCap));
    p.drawLine(141, 196, 157, 199);
    p.drawLine(189, 199, 205, 196);
    p.drawPolyline(QPolygonF{{148, 179}, {160, 205}, {173, 215}, {186, 205}, {197, 179}});
    p.setPen(ink);
    p.setBrush(QColor("#392737"));
    QPainterPath choker;
    choker.moveTo(151, 176);
    choker.quadTo(173, 192, 194, 176);
    choker.lineTo(198, 179);
    choker.quadTo(174, 201, 147, 179);
    choker.closeSubpath();
    p.drawPath(choker);
    QPainterPath moon;
    moon.addEllipse(QRectF(165, 213, 16, 18));
    p.setClipPath(moon);
    p.drawImage(0, 0, jacket);
    p.end();
    return result;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3) return 1;
    const QImage sheet(argv[1]);
    if (sheet.size() != QSize(1536, 1024) || !QDir::setCurrent(argv[2]))
        qFatal("Expected the Street stance sheet and an output directory");
    const auto art = silhouette(sheet);
    const auto jacket = torso(art);
    if (!legs(art).save("ground.png") || !jacket.save("jacket.png")
        || !listening(jacket).save("jacket-listening.png"))
        qFatal("Failed to save pose B sprites");
}
