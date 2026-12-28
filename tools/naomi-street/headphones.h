// Add the hidden neckline once to the sprite, behind both moving earcups.
void neckline(QPainter &p, const QImage &art) {
    const QPen ink(QColor("#21111d"), 2, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    p.setPen(Qt::NoPen);
    p.setCompositionMode(QPainter::CompositionMode_Clear);
    p.drawRect(QRect(596, 240, 46, 30));
    p.drawRect(QRect(703, 240, 47, 35));
    p.setCompositionMode(QPainter::CompositionMode_SourceOver);
    p.setPen(ink);
    QLinearGradient hood(581, 283, 761, 279);
    hood.setColorAt(0, QColor("#c281cf"));
    hood.setColorAt(.42, QColor("#82448c"));
    hood.setColorAt(1, QColor("#c880d6"));
    p.setBrush(hood);
    p.drawPolygon(QPolygonF{
        {575, 268}, {607, 266}, {640, 271}, {709, 273}, {750, 274}, {760, 279}, {745, 299}, {592, 301}});

    QLinearGradient skin(0, 242, 0, 342);
    skin.setColorAt(0, QColor("#d88e79"));
    skin.setColorAt(.32, QColor("#ffceaf"));
    skin.setColorAt(.78, QColor("#ffd9c3"));
    skin.setColorAt(1, QColor("#00ffd9c3"));
    QPainterPath neck;
    neck.moveTo(645, 236);
    neck.lineTo(645, 256);
    neck.cubicTo(641, 272, 603, 279, 593, 292);
    neck.lineTo(595, 342);
    neck.lineTo(741, 342);
    neck.lineTo(753, 294);
    neck.cubicTo(745, 283, 708, 278, 701, 258);
    neck.lineTo(701, 224);
    p.fillPath(neck, skin);
    p.drawPolyline(QPolygonF{{645, 237}, {645, 256}, {638, 265}, {611, 280}});
    p.drawPolyline(QPolygonF{{701, 228}, {701, 257}, {707, 266}, {733, 280}});
    p.setBrush(QColor("#352439"));
    p.drawPolygon(QPolygonF{{588, 318}, {605, 282}, {618, 276}, {602, 331}, {590, 340}});
    p.drawPolygon(QPolygonF{{733, 329}, {726, 279}, {738, 284}, {746, 318}, {742, 339}});
    p.setPen(QPen(QColor("#bc7266"), 2.2));
    p.drawLine(632, 299, 659, 304);
    p.drawLine(682, 305, 708, 301);
    p.setPen(ink);
    p.setBrush(QColor("#302132"));
    QPainterPath choker;
    choker.moveTo(634, 274);
    choker.quadTo(668, 305, 710, 276);
    choker.lineTo(712, 283);
    choker.quadTo(669, 314, 631, 281);
    choker.closeSubpath();
    p.drawPath(choker);
    p.save();
    QPainterPath moon;
    moon.addEllipse(QRectF(658, 314, 21, 23));
    p.setClipPath(moon);
    p.drawImage(0, 0, art);
    p.restore();
}

// Uncovered shirt and jacket lining, only visible while the arms unfold.
void jacket(QPainter &p) {
    const QPen ink(QColor("#1a0f1d"), 2, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    QLinearGradient shirt(0, 411, 0, 588);
    shirt.setColorAt(0, QColor("#302235"));
    shirt.setColorAt(.42, QColor("#25192a"));
    shirt.setColorAt(1, QColor("#110b17"));
    p.fillPath(shape({{569, 427},
                      {590, 418},
                      {688, 421},
                      {715, 447},
                      {713, 557},
                      {683, 584},
                      {553, 570},
                      {538, 529},
                      {499, 477},
                      {530, 438}}),
               shirt);
    p.fillPath(shape({{562, 501}, {656, 518}, {688, 512}, {668, 528}, {598, 522}}), QColor("#1a111f"));
    p.fillPath(shape({{582, 552}, {647, 540}, {615, 553}, {671, 569}}), QColor("#271a2a"));

    QLinearGradient folds(455, 431, 510, 575);
    folds.setColorAt(0, QColor("#443049"));
    folds.setColorAt(.34, QColor("#302236"));
    folds.setColorAt(.67, QColor("#251a29"));
    folds.setColorAt(1, QColor("#3c2a3e"));
    p.setPen(ink);
    p.setBrush(folds);
    p.drawPolygon(QPolygonF{{479, 418},
                            {491, 416},
                            {557, 428},
                            {585, 429},
                            {533, 572},
                            {509, 578},
                            {460, 560},
                            {453, 551},
                            {464, 497}});
    p.drawPolygon(QPolygonF{
        {703, 445}, {767, 439}, {783, 497}, {771, 560}, {744, 578}, {691, 588}, {685, 542}, {685, 502}});
    p.fillPath(shape({{464, 513}, {531, 533}, {468, 528}}), QColor("#160e18"));
    p.fillPath(shape({{764, 513}, {710, 566}, {765, 534}}), QColor("#1a121c"));
    p.fillPath(shape({{469, 537}, {532, 561}, {508, 559}}), QColor("#4a354f"));
    p.fillPath(shape({{689, 548}, {733, 510}, {692, 560}}), QColor("#452f46"));
    p.setBrush(QColor("#f5e5e6"));
    p.setPen(Qt::NoPen);
    p.drawPolygon(QPolygonF{{494, 411}, {511, 414}, {490, 475}, {476, 458}});
    p.setPen(ink);
    p.setBrush(QColor("#a364bc"));
    p.drawPolygon(QPolygonF{{555, 422}, {569, 417}, {575, 473}, {561, 479}});
    p.drawPolygon(QPolygonF{{739, 423}, {751, 417}, {727, 479}, {710, 473}});
    for (int dark = 0; dark < 2; ++dark) {
        p.setPen(dark ? QPen(QColor("#2d1e29"), 2, Qt::DotLine) : QPen(QColor("#d2b9c6"), 4.5));
        p.drawLine(585, 425, 533, 572);
        p.drawPolyline(QPolygonF{{699, 445}, {685, 500}, {688, 586}});
    }
}
// The face is turned slightly towards screen left. On the far side the
// temple hides the driver, leaving only a shaded cushion and a thin rim.
void wornCups() {
    const QPen ink(QColor("#1a1122"), 1.9, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
    QLinearGradient pad(0, 8, 0, 76);
    pad.setColorAt(0, QColor("#211323"));
    pad.setColorAt(.23, QColor("#543b58"));
    pad.setColorAt(.43, QColor("#352138"));
    pad.setColorAt(.84, QColor("#291831"));
    pad.setColorAt(1, QColor("#110d16"));
    auto far = blank({76, 87});
    QPainter edge(&far);
    edge.setRenderHint(QPainter::Antialiasing);
    edge.setPen(ink);
    edge.setBrush(pad);
    edge.drawRoundedRect(QRectF(24, 12, 31, 60), 13, 20);
    QPainterPath lip;
    lip.moveTo(35, 12);
    lip.cubicTo(20, 16, 20, 65, 36, 72);
    lip.lineTo(29, 71);
    lip.cubicTo(12, 65, 13, 19, 29, 13);
    lip.closeSubpath();
    QLinearGradient violet(0, 12, 0, 72);
    violet.setColorAt(0, QColor("#5d366a"));
    violet.setColorAt(.23, QColor("#ae74bf"));
    violet.setColorAt(.49, QColor("#7e4c96"));
    violet.setColorAt(1, QColor("#422149"));
    edge.setBrush(violet);
    edge.drawPath(lip);
    edge.end();
    save(far, "cup-far", far.rect());

    // Near ear in three-quarter view, with a recessed face, hinge and rim.
    auto near = blank({76, 87});
    QPainter p(&near);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(ink);
    p.setBrush(pad);
    p.drawEllipse(QRectF(12, 9, 39, 68));
    p.setBrush(QColor("#412448"));
    p.drawRoundedRect(QRectF(37, 1, 14, 21), 4, 4);
    QLinearGradient shell(0, 10, 0, 75);
    shell.setColorAt(0, QColor("#825291"));
    shell.setColorAt(.19, QColor("#e3a4ee"));
    shell.setColorAt(.35, QColor("#c584d8"));
    shell.setColorAt(.74, QColor("#9958ad"));
    shell.setColorAt(1, QColor("#60346e"));
    p.setBrush(shell);
    p.drawRoundedRect(QRectF(26, 10, 37, 65), 17, 29);
    p.setPen(QPen(QColor("#53305e"), 1.65));
    p.setBrush(violet);
    p.drawEllipse(QRectF(39, 16, 25, 54));
    p.setPen(QPen(QColor("#e2a6ed"), 1.65, Qt::SolidLine, Qt::RoundCap));
    p.drawArc(QRectF(41, 18, 21, 50), 59 * 16, 90 * 16);
    p.end();
    save(near, "cup-near", near.rect());
}

void headphones(const QImage &art) {
    QPainterPath left, right;
    left.moveTo(597, 280);
    left.cubicTo(595, 257, 619, 240, 638, 251);
    left.cubicTo(653, 260, 660, 295, 648, 311);
    left.cubicTo(629, 332, 594, 311, 597, 280);
    right.moveTo(748, 275);
    right.cubicTo(745, 251, 719, 239, 703, 255);
    right.cubicTo(685, 276, 682, 317, 708, 319);
    right.cubicTo(735, 323, 749, 300, 748, 275);
    save(cut(art, left), "cup-left", {588, 241, 76, 87});
    save(cut(art, right), "cup-right", {681, 241, 76, 87});
    wornCups();

    auto band = blank({260, 200});
    QPainter p(&band);
    p.setRenderHint(QPainter::Antialiasing);
    QPainterPath hoop;
    hoop.moveTo(20, 185);
    hoop.cubicTo(-13, -49, 273, -49, 240, 185);
    for (const auto &[color, width] :
         {std::pair{"#110c19", 21}, {"#763b83", 16}, {"#c581dc", 11}, {"#e6aaef", 4}}) {
        p.setPen(QPen(QColor(color), width));
        p.drawPath(hoop);
    }
    p.end();
    save(band, "headband", band.rect());
}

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
