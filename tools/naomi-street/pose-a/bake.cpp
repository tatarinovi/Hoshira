// Pose A. Both layers use the same 400 x 960 canvas and a sole line at y=952.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>

namespace {
QImage blank() {
    QImage image(400, 960, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    return image;
}

QImage artwork(const QImage &sheet) {
    auto art = sheet.copy(100, 0, 400, 960).convertToFormat(QImage::Format_ARGB32);
    // The ink separates the light laces, pockets and belt from the paper.
    // The floor shadow encloses the gap between the legs, so seed it too.
    QList<QPoint> queue{{0, 0}, {207, 640}};
    while (!queue.isEmpty()) {
        const auto p = queue.takeLast();
        if (!art.rect().contains(p) || qGray(art.pixel(p)) < 136) continue;
        art.setPixel(p, 0);
        for (auto offset : {QPoint(1, 0), QPoint(-1, 0), QPoint(0, 1), QPoint(0, -1)})
            queue.append(p + offset);
    }

    // Restore partial coverage of the exterior stroke without a paper halo.
    const auto mask = art;
    for (int y = 140; y < 916; ++y)
        for (int x = 32; x < 380; ++x) {
            auto c = mask.pixel(x, y);
            if (!qAlpha(c)) continue;
            if (qAlpha(mask.pixel(x - 1, y)) && qAlpha(mask.pixel(x + 1, y)) &&
                qAlpha(mask.pixel(x, y - 1)) && qAlpha(mask.pixel(x, y + 1))) continue;
            const int coverage = qBound(0, (192 - qGray(c)) * 255 / 169, 255);
            art.setPixel(x, y, qRgba(25, 15, 30, coverage));
        }
    return art;
}

QPainterPath legs() {
    QPainterPath p;
    p.moveTo(121, 422);
    p.lineTo(131, 343);
    p.lineTo(180, 319);
    p.lineTo(279, 329);
    p.lineTo(306, 356);
    p.lineTo(307, 423);
    p.lineTo(369, 780);
    p.lineTo(380, 915);
    // Trace the rubber soles where the shadow overlaps their outline.
    p.lineTo(369, 915);
    p.quadTo(371, 920, 370, 930);
    p.cubicTo(364, 943, 292, 948, 281, 936);
    p.quadTo(278, 929, 277, 931);
    p.cubicTo(268, 937, 231, 932, 229, 925);
    p.quadTo(227, 923, 228, 915);
    p.lineTo(180, 915);
    p.cubicTo(186, 919, 189, 928, 188, 943);
    p.cubicTo(186, 955, 118, 955, 115, 943);
    p.quadTo(112, 932, 118, 915);
    p.lineTo(80, 915);
    p.lineTo(80, 450);
    p.lineTo(118, 434);
    p.closeSubpath();
    return p;
}

QPainterPath jacket() {
    QPainterPath p;
    // Clip exactly over the top seams of the two ear cups and under the jaw.
    p.moveTo(30, 169);
    p.lineTo(165, 169);
    p.lineTo(177, 171);
    p.cubicTo(183, 158, 199, 159, 205, 166);
    p.lineTo(205, 156);
    p.lineTo(216, 162);
    p.lineTo(237, 148);
    p.lineTo(237, 166);
    p.cubicTo(247, 155, 263, 164, 268, 178);
    p.lineTo(380, 178);
    p.lineTo(380, 430);
    // Follow the visible edges of the thumbs at the pocket openings.
    p.lineTo(307, 432);
    p.quadTo(302, 418, 294, 410);
    p.cubicTo(287, 416, 280, 417, 279, 409);
    p.lineTo(290, 399);
    p.lineTo(286, 376);
    p.lineTo(281, 375);
    p.lineTo(276, 375);
    p.lineTo(272, 340);
    p.cubicTo(240, 329, 203, 330, 174, 333);
    p.lineTo(160, 366);
    p.lineTo(137, 357);
    p.lineTo(139, 392);
    p.quadTo(153, 390, 160, 396);
    p.lineTo(177, 408);
    p.cubicTo(175, 416, 163, 412, 155, 406);
    p.quadTo(139, 416, 126, 432);
    p.lineTo(119, 423);
    p.lineTo(30, 427);
    p.closeSubpath();
    return p;
}

QImage lower(const QImage &art, const QPainterPath &coat) {
    auto layer = blank();
    QPainter p(&layer);
    p.setRenderHint(QPainter::Antialiasing);
    p.setClipPath(legs());
    p.drawImage(0, 0, art);
    // Occluded fabric keeps the pockets and belt solid during a breath.
    QLinearGradient fabric(0, 335, 0, 418);
    fabric.setColorAt(0, QColor("#201625"));
    fabric.setColorAt(1, QColor("#38273c"));
    p.fillPath(coat, fabric);
    return layer;
}

QImage upper(const QImage &art, const QPainterPath &coat) {
    auto layer = blank();
    QPainter p(&layer);
    p.setRenderHint(QPainter::Antialiasing);
    p.setClipPath(coat);
    p.drawImage(0, 0, art);
    p.setClipping(false);
    // Extend the shaded neck behind the separate animated head.
    QLinearGradient neck(220, 149, 220, 165);
    neck.setColorAt(0, QColor("#d58a70"));
    neck.setColorAt(1, QColor("#d48c79"));
    p.setPen(Qt::NoPen);
    p.setBrush(neck);
    p.drawPolygon(QPolygonF{{204, 163}, {204, 143}, {229, 133}, {237, 146}, {237, 152},
                            {216, 165}});
    p.setPen(QPen(QColor("#27121b"), 1.4));
    p.drawPolyline(QPolygonF{{204, 163}, {204, 143}, {229, 133}, {237, 146}, {237, 152}});
    return layer;
}

// In the listening pose the shared head rig already carries the ear cups.
QImage listening(QImage layer) {
    QPainter p(&layer);
    p.setRenderHint(QPainter::Antialiasing);
    p.setCompositionMode(QPainter::CompositionMode_Clear);
    p.fillRect(QRect(176, 160, 27, 27), Qt::transparent);
    p.fillRect(QRect(238, 160, 30, 26), Qt::transparent);
    p.setCompositionMode(QPainter::CompositionMode_SourceOver);

    const QPen ink(QColor("#21101e"), 1.25, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    p.setPen(ink);
    QLinearGradient hood(168, 173, 270, 182);
    hood.setColorAt(0, QColor("#9452a5"));
    hood.setColorAt(.48, QColor("#643974"));
    hood.setColorAt(1, QColor("#b674c6"));
    p.setBrush(hood);
    p.drawPolygon(QPolygonF{{169, 172}, {197, 171}, {246, 175}, {271, 184},
                            {266, 197}, {181, 195}});

    QLinearGradient skin(0, 150, 0, 214);
    skin.setColorAt(0, QColor("#d58a70"));
    skin.setColorAt(.24, QColor("#df9987"));
    skin.setColorAt(.50, QColor("#ffd3bc"));
    skin.setColorAt(.76, QColor("#ffc9b5"));
    skin.setColorAt(1, QColor("#ffd5c1"));
    QPainterPath neck;
    neck.moveTo(204, 150);
    neck.lineTo(204, 161);
    neck.cubicTo(203, 177, 191, 175, 176, 188);
    neck.lineTo(181, 205);
    neck.lineTo(191, 209);
    neck.lineTo(196, 214);
    neck.lineTo(261, 214);
    neck.lineTo(271, 208);
    neck.lineTo(266, 191);
    neck.cubicTo(255, 179, 238, 181, 237, 161);
    neck.lineTo(237, 150);
    // Keep the original crescent pendant inside the reconstructed neckline.
    QPainterPath pendant;
    pendant.addEllipse(QRectF(217, 199, 17, 17));
    p.fillPath(neck.subtracted(pendant), skin);
    p.save();
    p.setClipRect(170, 150, 105, 42);
    p.setBrush(Qt::NoBrush);
    p.drawPath(neck);
    p.restore();

    QLinearGradient fabric(0, 180, 0, 216);
    fabric.setColorAt(0, QColor("#251626"));
    fabric.setColorAt(1, QColor("#432d41"));
    p.setBrush(fabric);
    QPainterPath straps;
    straps.addPolygon(QPolygonF{{181, 209}, {182, 184}, {193, 178}, {189, 205}, {190, 210}});
    straps.addPolygon(QPolygonF{{262, 217}, {260, 205}, {254, 182}, {263, 187}, {270, 215}});
    p.drawPath(straps);

    p.setPen(QPen(QColor("#b56a60"), 1.15));
    p.drawPolyline(QPolygonF{{201, 180}, {225, 200}, {242, 180}});
    p.drawLine(198, 192, 211, 195);
    p.drawLine(237, 195, 251, 193);
    p.setPen(ink);
    p.setBrush(QColor("#302132"));
    QPainterPath choker;
    choker.moveTo(200, 172);
    choker.quadTo(221, 194, 241, 173);
    choker.lineTo(244, 177);
    choker.quadTo(223, 204, 196, 176);
    choker.closeSubpath();
    p.drawPath(choker);
    return layer;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3) qFatal("Usage: pose-a-bake stances.png output-directory");
    const QImage sheet(argv[1]);
    if (sheet.size() != QSize(1536, 1024) || !QDir::setCurrent(argv[2]))
        qFatal("Expected the Street stances sheet and an output directory");
    const auto art = artwork(sheet);
    const auto coat = jacket();
    const auto body = upper(art, coat);
    if (!lower(art, coat).save("ground.png") || !body.save("jacket.png") ||
        !listening(body).save("jacket-listening.png"))
        qFatal("Cannot write pose A");
}
