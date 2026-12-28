// Offline rig for the leaning Street drawing. Coordinates are in source pixels.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPainterPath>

namespace {
QPainterPath shape(std::initializer_list<QPointF> points) {
    QPainterPath p;
    p.addPolygon(QPolygonF(points));
    p.closeSubpath();
    return p;
}

QImage blank(QSize size) {
    QImage layer(size, QImage::Format_ARGB32_Premultiplied);
    layer.fill(Qt::transparent);
    return layer;
}

void save(const QImage &layer, const char *name, QRect crop) {
    if (!layer.copy(crop).save(QString(name) + ".png")) qFatal("Cannot write %s", name);
}

QImage cut(const QImage &art, const QPainterPath &path) {
    QImage layer = blank(art.size());
    QPainter p(&layer);
    p.setRenderHint(QPainter::Antialiasing);
    p.setClipPath(path);
    p.drawImage(0, 0, art);
    return layer;
}

#include "headphones.h"
void body(const QImage &art) {
    // Boots and belt stay grounded. Extend the waistband behind the jacket so
    // the pivot at the outer shoulder can lift the free sleeve on each breath.
    const auto hem = shape({{380, 264}, {597, 264}, {609, 254}, {623, 249}, {637, 249},
                            {645, 254}, {645, 234}, {702, 220}, {702, 253}, {715, 249},
                            {728, 251}, {741, 259}, {747, 269}, {860, 269}, {860, 590},
                            {723, 621}, {701, 629}, {699, 650}, {686, 654}, {679, 604},
                            {642, 596}, {595, 584}, {539, 575}, {518, 606}, {511, 616}, {505, 619},
                            {500, 617}, {469, 600}, {445, 581}, {380, 580}});
    auto lower = cut(art, shape({{470, 599}, {496, 608}, {531, 562}, {689, 597}, {701, 620},
                                 {722, 611}, {730, 672}, {730, 1536}, {150, 1536}, {150, 598}}));
    QPainter under(&lower);
    under.setRenderHint(QPainter::Antialiasing);
    under.fillPath(shape({{464, 585}, {471, 601}, {509, 619}, {541, 574}, {677, 604},
                          {687, 652}, {694, 656}, {722, 638}, {715, 601}, {534, 555}}),
                   QColor("#21192a"));
    under.end();
    save(lower, "ground", {150, 550, 590, 986});

    auto upper = cut(art, hem);
    QPainter collar(&upper);
    collar.setRenderHint(QPainter::Antialiasing);
    collar.setPen(QPen(QColor("#241322"), 2));
    collar.setBrush(QColor("#d88e79"));
    collar.drawPolygon(QPolygonF{{644, 214}, {684, 201}, {701, 226}, {667, 247}, {645, 237}});
    collar.setPen(Qt::NoPen);
    collar.drawPolygon(QPolygonF{{646, 227}, {700, 224}, {700, 235}, {667, 253}, {646, 241}});
    neckline(collar, art);
    collar.end();
    save(upper, "jacket", {400, 200, 450, 195});
    save(upper, "folded", {400, 391, 450, 279});
    QPainter moving(&upper);
    moving.setRenderHint(QPainter::Antialiasing);
    jacket(moving);
    moving.end();
    save(upper, "open", {400, 391, 450, 279});
}

void eyes(QImage &head) {
    constexpr QRect patch(585, 140, 155, 50);
    QPainterPath openings;
    openings.moveTo(605, 167);
    openings.cubicTo(617, 162, 633, 163, 642, 173);
    openings.quadTo(642, 181, 622, 180);
    openings.quadTo(612, 180, 605, 167);
    openings.moveTo(683, 169);
    openings.cubicTo(691, 160, 709, 155, 721, 159);
    openings.quadTo(716, 176, 699, 174.5);
    openings.quadTo(686, 175, 683, 169);
    QPainter face(&head);
    face.setRenderHint(QPainter::Antialiasing);
    face.setCompositionMode(QPainter::CompositionMode_Clear);
    face.fillPath(openings, Qt::black);
    face.end();

    // The irises slide underneath a fixed lash line. Both glints stay on the
    // iris even when the character looks up towards the top of the monitor.
    auto whites = blank(head.size()), irises = blank(head.size()), blink = blank(head.size());
    QPainter sclera(&whites), iris(&irises), lid(&blink);
    iris.setRenderHint(QPainter::Antialiasing);
    lid.setRenderHint(QPainter::Antialiasing);
    for (const bool left : {true, false}) {
        const QPointF center = left ? QPointF(628, 170) : QPointF(702, 164);
        QLinearGradient white(center - QPointF(0, 7), center + QPointF(0, 8));
        white.setColorAt(0, QColor("#b59cb0"));
        white.setColorAt(.48, QColor("#fffbff"));
        sclera.fillRect(QRectF(center.x() - 27, center.y() - 14, 54, 29), white);
        QLinearGradient violet(center - QPointF(0, 10), center + QPointF(0, 10));
        violet.setColorAt(0, QColor("#160e23"));
        violet.setColorAt(.5, QColor("#6c3396"));
        violet.setColorAt(1, QColor("#efacff"));
        iris.setPen(QPen(QColor("#281532"), 1.8));
        iris.setBrush(violet);
        iris.drawEllipse(center, 10.2, 10.4);
        iris.setPen(Qt::NoPen);
        iris.setBrush(QColor("#1c102f"));
        iris.drawEllipse(center - QPointF(0, 1), 4, 5.6);
        iris.setBrush(QColor("#fff4ff"));
        iris.drawEllipse(center - QPointF(4.3, 2.8), 1.85, 1.85);
        iris.drawEllipse(center + QPointF(6, 4), 1.15, 1.15);

        lid.save();
        lid.translate(center);
        lid.rotate(left ? 8 : -12);
        if (!left) lid.scale(-1, 1);
        QLinearGradient skin(0, -14, 0, 12);
        skin.setColorAt(0, QColor("#eeac92"));
        skin.setColorAt(.65, QColor("#ffd7be"));
        skin.setColorAt(1, QColor("#ffe0cc"));
        QPainterPath mask;
        mask.moveTo(-29, -5);
        if (left) mask.cubicTo(-18, -16, 7, -16, 17, 1);
        else mask.cubicTo(-19, -17, 15, -16, 24, 1);
        mask.quadTo(21, 14, -7, 13);
        mask.quadTo(-21, 13, -29, -5);
        lid.fillPath(mask, skin);
        QPainterPath lash;
        lash.moveTo(-27, 1);
        lash.cubicTo(-13, 6, -6, 11, 16, 4);
        lash.cubicTo(0, 14, -18, 11, -27, 1);
        lid.fillPath(lash, QColor("#1b0f1f"));
        lid.restore();
    }
    sclera.end();
    iris.end();
    lid.end();
    save(whites, "sclera", patch);
    save(irises, "irises", patch);
    save(blink, "blink", patch);
}

void portrait(const QImage &art) {
    // The bob goes behind the neck and the ear. The front plane can turn
    // independently, with a small overlap of dark hair behind the fringe.
    auto hair = cut(art, shape({{500, 0}, {812, 0}, {812, 264}, {742, 263}, {727, 246},
                                {703, 247}, {703, 217}, {641, 218}, {642, 248}, {626, 246},
                                {600, 262}, {500, 262}}));
    QPainter back(&hair);
    QLinearGradient shadow(0, 150, 0, 223);
    shadow.setColorAt(0, QColor("#37263d"));
    shadow.setColorAt(1, QColor("#170f1b"));
    back.fillPath(shape({{588, 151}, {631, 109}, {686, 86}, {733, 149}, {755, 151},
                         {760, 172}, {749, 194}, {728, 201}, {702, 231}, {640, 240},
                         {603, 206}, {587, 196}}), shadow);
    back.end();
    save(hair, "bob", {500, 0, 320, 270});
    auto head = cut(art, shape({{582, 109}, {605, 76}, {633, 53}, {657, 44}, {674, 45},
                                {696, 55}, {712, 73}, {728, 104}, {738, 137}, {740, 155},
                                {752, 150}, {758, 156}, {760, 173}, {750, 191}, {735, 200},
                                {737, 178}, {727, 210}, {709, 244}, {717, 211}, {702, 228},
                                {684, 241}, {667, 250}, {643, 239}, {624, 226}, {610, 208},
                                {593, 197}, {587, 188}, {581, 168}, {578, 139}}));
    eyes(head);
    save(head, "head", {510, 0, 280, 260});
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3) return 1;
    auto art = QImage(argv[1]).convertToFormat(QImage::Format_ARGB32);
    if (art.size() != QSize(1024, 1536) || !QDir::setCurrent(argv[2]))
        qFatal("Expected the leaning Street sprite and an output directory");
    for (int y = 0; y < art.height(); ++y) {
        auto line = reinterpret_cast<QRgb *>(art.scanLine(y));
        for (int x = 0; x < art.width(); ++x) {
            const int alpha = qAlpha(line[x]);
            if (alpha < 12) line[x] = 0;
            else if (alpha > 240) line[x] |= 0xff000000;
        }
    }
    body(art);
    headphones(art);
    palm();
    sleeves(art);
    portrait(art);
}
