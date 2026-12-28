// Offline sprite stage. All control points are in the unscaled Street sheet.
// The playback process only needs the atlas, never a painter or the source art.
#include <QDir>
#include <QFile>
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <QTextStream>
#include <cmath>
#include <numbers>

namespace {
constexpr int left = 52, width = 416, height = 1024, split = 576;
constexpr int columns = 10, frames = 60, period = 5000;
constexpr int tileW = width * 5 / 8, tileH = split * 5 / 8, displayH = height * 5 / 8;
using Points = std::initializer_list<QPointF>;

QImage blank(int w = width, int h = height) {
    QImage im(w, h, QImage::Format_ARGB32_Premultiplied);
    im.fill(Qt::transparent);
    return im;
}

void save(const QImage &im, const QString &name) {
    if (!im.save(name + ".png")) qFatal("Cannot save %s", qPrintable(name));
}

// The ink outline encloses the white shoes, lashes and sleeve inlays.
// Flood the paper from the exterior and the enclosed gaps in the drawing.
QImage silhouette(const QString &file) {
    QImage sheet(file);
    if (sheet.size() != QSize(1536, 1024)) qFatal("Expected the Street B sheet");
    auto art = blank();
    QImage paper(sheet.size(), QImage::Format_Grayscale8);
    paper.fill(0);
    QList<QPoint> stack{{60, 15},   {422, 15},  {195, 80},  {334, 82},  {341, 119}, {192, 134},
                        {207, 158}, {229, 160}, {343, 387}, {261, 478}, {107, 504}, {402, 505}};
    while (!stack.empty()) {
        auto pt = stack.takeLast();
        const int x = pt.x(), y = pt.y();
        if (x < left || x >= left + width || y < 12 || y > 1010 || paper.constScanLine(y)[x]) continue;
        QRgb c = sheet.pixel(pt);
        if (qGreen(c) < 198 || qRed(c) - qGreen(c) > 24) continue;
        paper.scanLine(y)[x] = 1;
        stack.append({x - 1, y});
        stack.append({x + 1, y});
        stack.append({x, y - 1});
        stack.append({x, y + 1});
    }
    for (int y = 12; y <= 1010; ++y)
        for (int x = left; x < left + width; ++x) {
            QRgb c = sheet.pixel(x, y);
            if (paper.constScanLine(y)[x]) continue;
            bool edge = false;
            for (int j = -1; j <= 1; ++j)
                for (int i = -1; i <= 1; ++i)
                    edge |= paper.constScanLine(y + j)[x + i];
            if (edge && qGreen(c) > 54 && qRed(c) - qGreen(c) < 26) {
                const int a = qBound(0, (241 - qGreen(c)) * 255 / 216, 255);
                c = qPremultiply(qRgba(42, 25, 43, a));
            }
            art.setPixel(x - left, y, c);
        }
    return art;
}

QPainterPath path(Points points) {
    QPainterPath polygon;
    polygon.addPolygon(QPolygonF(points));
    polygon.closeSubpath();
    return polygon;
}

QImage cut(const QImage &art, Points outline, Points overlap = {}, QColor ink = QColor("#281a2d")) {
    auto layer = blank();
    QPainter p(&layer);
    p.setRenderHint(QPainter::Antialiasing);
    p.translate(-left, 0);
    if (overlap.size()) p.fillPath(path(overlap), ink);
    p.setClipPath(path(outline));
    p.drawImage(left, 0, art);
    return layer;
}

// Cover the iris with an eyelid, preserving the eye corners and the brows.
// The lash is drawn as a tapered curve. No scaling of the eye or the face.
QImage lids(double close) {
    auto out = blank();
    QPainter p(&out);
    p.setRenderHint(QPainter::Antialiasing);
    p.translate(-left, 0);
    auto lid = [&](QPointF center, double angle, double half, bool mirror) {
        p.save();
        p.translate(center);
        p.rotate(angle);
        if (mirror) p.scale(-1, 1);
        const double h = half, y = -8.8 + 14 * close;
        QLinearGradient skin(0, -9, 0, 7);
        skin.setColorAt(0, QColor("#f5ad95"));
        skin.setColorAt(.45, QColor("#ffceb7"));
        skin.setColorAt(1, QColor("#ffdecb"));
        QPainterPath mask;
        mask.moveTo(-h + 1, -2);
        mask.cubicTo(-h + 4, -10, -2, -10, h - 1, -5);
        mask.quadTo(h + 2, 0, h - 1, close == 1 ? 6 : 0);
        if (close == 1)
            mask.cubicTo(h - 5, 10, -h + 4, 10, -h + 1, 2);
        else
            mask.quadTo(0, y * 1.85, -h + 1, 0);
        mask.closeSubpath();
        p.fillPath(mask, skin);
        QPainterPath lash;
        lash.moveTo(-h - 2, 0);
        lash.quadTo(-h + 4, 2 * close - 2, -h + 3, 2 * close - 1);
        lash.cubicTo(-h * .5, y - 1.8, h * .52, y - 2.4, h, close * 2);
        lash.cubicTo(h * .52, y + .6, -h * .57, y + 2.4, -h + 2, close * 3 + 1);
        lash.closeSubpath();
        p.fillPath(lash, QColor("#231425"));
        p.restore();
    };
    lid({244, 116}, -9, 13.6, false);
    lid({286, 100}, -26, 15.7, true);
    return out;
}

struct Rig {
    QImage legs, armL, armR, torso, neck, lockL, lockR, face, collar;
    QImage half = lids(.55), shut = lids(1);

    explicit Rig(const QImage &art) {
        // The waist sits behind the hem. Free hands belong to their sleeves.
        legs = cut(
            art, {{220, 307}, {313, 307}, {318, 360}, {318, 377},  {340, 378}, {342, 390}, {353, 418},
                  {376, 464}, {377, 564}, {461, 580}, {461, 1011}, {60, 1011}, {60, 586},  {141, 564},
                  {141, 463}, {171, 418}, {174, 399}, {182, 389},  {194, 375}, {216, 375}, {220, 360}},
            {{177, 321}, {355, 321}, {352, 381}, {341, 389}, {183, 389}, {177, 380}}, QColor("#150e1b"));
        armL = cut(
            art,
            {{60, 218}, {181, 218}, {182, 384}, {171, 401}, {171, 418}, {146, 451}, {138, 560}, {60, 560}},
            {{170, 227}, {197, 228}, {190, 353}, {173, 380}});
        armR = cut(art,
                   {{361, 212},
                    {455, 212},
                    {455, 562},
                    {381, 562},
                    {379, 461},
                    {358, 429},
                    {353, 421},
                    {349, 405},
                    {346, 393},
                    {342, 392},
                    {352, 370},
                    {361, 320}},
                   {{339, 222}, {370, 229}, {357, 382}, {339, 353}});
        torso = cut(art, {{134, 171}, {215, 171}, {244, 166}, {259, 176}, {292, 176}, {315, 168},
                          {398, 171}, {398, 227}, {365, 226}, {362, 234}, {362, 322}, {351, 356},
                          {355, 370}, {321, 377}, {312, 332}, {274, 329}, {226, 332}, {216, 375},
                          {176, 372}, {179, 343}, {182, 235}, {173, 227}, {148, 228}},
                    {{194, 189}, {225, 171}, {302, 171}, {345, 184}, {325, 221}, {210, 221}},
                    QColor("#b177bb"));
        // A shaded neck continues under the jaw as the skull swivels. Its lower
        // edge tucks under the original choker and both headphone cups.
        neck = cut(art, {{261, 158}, {281, 156}, {294, 144}, {296, 184}, {260, 184}},
                   {{256, 132}, {298, 129}, {296, 179}, {261, 180}}, QColor("#ed9c84"));
        lockL = cut(art, {{166, 45},
                          {220, 45},
                          {220, 91},
                          {226, 121},
                          {231, 137},
                          {231, 154},
                          {237, 162},
                          {229, 165},
                          {232, 173},
                          {219, 171},
                          {199, 170},
                          {167, 163}});
        lockR = cut(art, {{313, 43},
                          {369, 49},
                          {371, 155},
                          {337, 160},
                          {302, 156},
                          {294, 163},
                          {301, 132},
                          {308, 118},
                          {320, 104},
                          {322, 86},
                          {317, 72}});
        face =
            cut(art, {{176, 11},  {355, 11},  {355, 48},  {325, 63},  {321, 104}, {313, 135}, {299, 156},
                      {294, 158}, {294, 140}, {287, 148}, {279, 156}, {273, 156}, {260, 151}, {259, 155},
                      {246, 156}, {232, 159}, {221, 143}, {211, 111}, {211, 68},  {176, 64}},
                {{216, 58},
                 {311, 56},
                 {326, 99},
                 {310, 140},
                 {299, 156},
                 {294, 139},
                 {258, 143},
                 {261, 157},
                 {243, 160},
                 {237, 158},
                 {233, 150},
                 {208, 113}},
                QColor("#231725"));
        collar = cut(art,
                     {{227, 177},
                      {231, 165},
                      {241, 159},
                      {252, 156},
                      {258, 161},
                      {264, 177},
                      {284, 179},
                      {291, 162},
                      {303, 156},
                      {317, 160},
                      {324, 174},
                      {327, 210},
                      {219, 210}},
                     {{228, 177},
                      {236, 165},
                      {252, 158},
                      {262, 180},
                      {288, 180},
                      {295, 159},
                      {309, 159},
                      {321, 174},
                      {315, 197},
                      {235, 196}});
    }

    QImage pose(int frame) const {
        constexpr double tau = 2 * std::numbers::pi;
        const double t = frame * tau / frames;
        const double breath = -std::cos(t) + .15 * std::sin(2 * t);
        const double sway = std::sin(t - .22);
        auto out = blank();
        QPainter p(&out);
        p.setRenderHint(QPainter::SmoothPixmapTransform);
        p.translate(-left, 0);
        const auto draw = [&](const QImage &layer) { p.drawImage(left, 0, layer); };
        const auto pivot = [&](double x, double y, double deg) {
            p.translate(x, y);
            p.rotate(deg);
            p.translate(-x, -y);
        };
        draw(legs);
        p.translate(1.25 * sway, -2.3 - 3.35 * breath);
        // Rock very slightly around the belt. A translation alone snaps the
        // jacket to whole pixels in the Qt raster engine, unlike the sleeves.
        pivot(268, 329, .29 * std::sin(t + .41));
        p.save();
        pivot(180, 230, .54 * std::sin(t - .57));
        draw(armL);
        p.restore();
        p.save();
        pivot(359, 230, -.48 * std::sin(t - .79));
        draw(armR);
        p.restore();
        draw(torso);
        draw(neck);
        p.save();
        // Align the original ~21 degree eye line, retaining a slight head tilt.
        p.translate(7 + 1.45 * std::sin(t - .4), -.6 + .9 * std::cos(t - .28));
        pivot(265, 108, 18.8 + 1.35 * std::sin(t - .18));
        p.save();
        pivot(219, 58, 3.3 * std::sin(t - .75) + .95 * std::sin(2 * t - 1.1));
        draw(lockL);
        p.restore();
        p.save();
        pivot(317, 61, 3.8 * std::sin(t - .88) + 1.1 * std::sin(2 * t - 1.36));
        draw(lockR);
        p.restore();
        draw(face);
        if (frame == 32) draw(shut);
        if (frame == 31 || frame == 33) draw(half);
        p.restore();
        draw(collar);
        return out;
    }
};

void checkPose(const QImage &pose, const QImage &previous) {
    // The top, centre seam, and neck may never expose the background.
    for (QRect joint : {QRect(270, 152, 10, 42), QRect(187, 342, 154, 32), QRect(207, 188, 108, 136)})
        for (int y = joint.top(); y <= joint.bottom(); ++y)
            for (int x = joint.left(); x <= joint.right(); ++x)
                if (qAlpha(pose.pixel(x - left, y)) < 240) qFatal("Gap at %d,%d", x, y);
    // Detect integer snapping on the slow part of the breathing cycle.
    int delta = 0;
    for (int y = 188; y < 316; ++y)
        for (int x = 180; x < 344; ++x)
            delta += std::abs(qGreen(pose.pixel(x - left, y)) - qGreen(previous.pixel(x - left, y)));
    if (delta < 100 || delta > 90000) qFatal("Discontinuous breath: %d", delta);
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3) qFatal("Usage: bake path/to/model.png output");
    const Rig rig(silhouette(argv[1]));
    if (!QDir().mkpath(QString::fromLocal8Bit(argv[2]) + "/layers") || !QDir::setCurrent(argv[2]))
        qFatal("Output directory unavailable");
    save(rig.legs, "layers/01-waist");
    save(rig.armL, "layers/02-sleeve-left");
    save(rig.armR, "layers/03-sleeve-right");
    save(rig.torso, "layers/04-jacket");
    save(rig.neck, "layers/05-neck");
    save(rig.lockL, "layers/06-hair-left");
    save(rig.lockR, "layers/07-hair-right");
    save(rig.face, "layers/08-head");
    save(rig.half, "layers/09-half");
    save(rig.shut, "layers/10-blink");
    save(rig.collar, "layers/11-headphones");
    const auto first = rig.pose(0);
    if (first != rig.pose(frames) || first == rig.pose(frames - 1)) qFatal("Idle seam error");
    save(first, "rest");
    save(rig.pose(32), "blink");
    auto atlas = blank(tileW * columns, tileH * (frames / columns));
    auto fixed = first.copy(0, split, width, height - split);
    QPainter p(&atlas);
    auto previous = rig.pose(frames - 1);
    for (int i = 0; i < frames; i++) {
        auto frame = rig.pose(i);
        checkPose(frame, previous);
        previous = frame;
        if (fixed != frame.copy(0, split, width, height - split)) qFatal("Static layer moved");
        auto tile = frame.copy(0, 0, width, split)
                        .scaled(tileW, tileH, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        p.drawImage((i % columns) * tileW, (i / columns) * tileH, tile);
    }
    p.end();
    save(atlas, "idle");
    save(fixed.scaled(tileW, displayH - tileH, Qt::IgnoreAspectRatio, Qt::SmoothTransformation), "base");
    QFile script("Strip.js");
    if (!script.open(QFile::WriteOnly)) qFatal("Cannot write layout");
    QTextStream(&script) << "const frames = " << frames << "\nconst columns = " << columns
                         << "\nconst period = " << period << "\nconst tileWidth = " << tileW
                         << "\nconst tileHeight = " << tileH << "\nconst height = " << displayH << "\n";
}
