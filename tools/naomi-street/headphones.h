// One palm in local coordinates, with its wrist tucked inside the ribbed cuff.
// Mirrored by the right arm; the finger contours wrap over the outer shell.
void palm() {
    auto hand = blank({70, 161});
    QPainter p(&hand);
    p.setRenderHint(QPainter::Antialiasing);
    QLinearGradient skin(8, 77, 59, 32);
    skin.setColorAt(0, QColor("#c97a6c"));
    skin.setColorAt(.32, QColor("#ffb899"));
    skin.setColorAt(.74, QColor("#ffdcc5"));
    skin.setColorAt(1, QColor("#ffe9da"));
    p.setPen(QPen(QColor("#381829"), 1.9, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p.setBrush(skin);
    QPainterPath h;
    h.moveTo(5, 159);
    h.lineTo(15, 72);
    h.cubicTo(15, 65, 5, 56, 9, 40);
    h.lineTo(14, 23);
    h.quadTo(17, 18, 20, 22);
    h.lineTo(26, 13);
    h.quadTo(30, 8, 34, 13);
    h.lineTo(40, 8);
    h.quadTo(45, 4, 48, 10);
    h.lineTo(54, 9);
    h.quadTo(62, 11, 55, 17);
    h.lineTo(44, 26);
    h.lineTo(40, 41);
    h.cubicTo(42, 48, 46, 45, 53, 39);
    h.quadTo(62, 33, 61, 42);
    h.lineTo(52, 55);
    h.cubicTo(43, 65, 38, 66, 39, 74);
    h.lineTo(51, 159);
    h.closeSubpath();
    p.drawPath(h);
    p.setPen(QPen(QColor("#a65250"), 1.4, Qt::SolidLine, Qt::RoundCap));
    p.drawPolyline(QPolygonF{{20, 22}, {16, 31}, {15, 40}});
    p.drawPolyline(QPolygonF{{34, 13}, {25, 25}, {22, 36}});
    p.drawPolyline(QPolygonF{{48, 10}, {34, 23}, {29, 37}});
    p.setPen(Qt::NoPen);
    p.setBrush(QColor("#eb997d"));
    p.drawPolygon(QPolygonF{{14, 69}, {33, 75}, {39, 68}, {40, 82}, {13, 78}});
    p.end();
    save(hand, "palm", hand.rect());
}

void sleeves(const QImage &art) {
    auto left = cut(
        art, shape({{442, 518}, {448, 505}, {478, 485}, {505, 485}, {559, 450}, {576, 456}, {608, 482},
                    {632, 512}, {644, 531}, {635, 553}, {630, 565}, {619, 570}, {603, 574}, {574, 574},
                    {545, 571}, {504, 565}, {473, 556}, {453, 546}, {445, 534}, {442, 519}}));
    auto right = cut(art, shape({{568, 457},
                                 {586, 433},
                                 {600, 432},
                                 {631, 435},
                                 {657, 429},
                                 {677, 434},
                                 {698, 455},
                                 {735, 449},
                                 {775, 495},
                                 {802, 527},
                                 {802, 536},
                                 {793, 550},
                                 {770, 563},
                                 {750, 566},
                                 {699, 558},
                                 {673, 532},
                                 {648, 520},
                                 {605, 483}}));
    for (bool striped : {true, false}) {
        auto &sleeve = striped ? left : right;
        QPainter p(&sleeve);
        p.setRenderHint(QPainter::Antialiasing);
        p.setCompositionMode(QPainter::CompositionMode_DestinationOver);
        p.setPen(QPen(QColor("#1d1522"), 2));
        p.setBrush(QColor("#2e2134"));
        if (striped) {
            p.drawRoundedRect(QRectF(445, 477, 138, 82), 38, 38);
            p.drawRoundedRect(QRectF(596, 479, 74, 80), 22, 22);
            p.drawRoundedRect(QRectF(642, 484, 40, 69), 10, 10);
        } else {
            p.drawRoundedRect(QRectF(664, 474, 125, 80), 33, 33);
            p.save();
            p.translate(601, 460);
            p.rotate(18);
            p.drawRoundedRect(QRectF(-29, -28, 61, 60), 12, 12);
            p.restore();
        }
    }
    save(left, "forearm-left", {425, 440, 265, 146});
    save(right, "forearm-right", {555, 420, 264, 166});
}
