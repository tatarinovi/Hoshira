// Разделение фронтального портрета. Все слои остаются на общем холсте.
#include "head_blink.h"
#include <QDir>
#include <QPainterPath>
#include <stdexcept>

namespace {
enum Part { Back, EarL, EarR, Face, Eyes, LockL, LockR, Bangs, Count };
constexpr const char *names[] = {"hair_back", "ear_l",  "ear_r",  "face",
                                 "eyes",      "hair_l", "hair_r", "fringe"};

QPainterPath shape(std::initializer_list<QPointF> vertices) {
    QPainterPath path;
    path.moveTo(*vertices.begin());
    for (auto point : vertices)
        path.lineTo(point);
    path.closeSubpath();
    return path;
}
const auto earL = shape({{220, 24},
                         {302, 24},
                         {295, 53.5},
                         {299, 57.5},
                         {292, 60.5},
                         {282, 67.1},
                         {273, 76},
                         {264, 87},
                         {259.5, 96.6},
                         {257, 91.5},
                         {220, 92}});
const auto earR = shape({{338, 24},
                         {415, 24},
                         {415, 93},
                         {382, 92},
                         {379, 98},
                         {371, 83.7},
                         {363, 73.5},
                         {354.8, 66.3},
                         {347, 61.5},
                         {340, 58},
                         {345, 53.5}});
const auto jaw =
    shape({{273, 97},      {370, 96},      {378, 138},     {377, 145},   {376, 151},     {374, 156},
           {371, 160.8},   {366, 165},     {358.7, 166},   {357, 166.4}, {354.4, 171.8}, {350.9, 176.9},
           {345.6, 182.8}, {340.6, 187.2}, {335.3, 190.5}, {329, 194.8}, {324, 198.1},   {321, 199.5},
           {318, 199.5},   {314.7, 198},   {307, 193.7},   {300, 188.4}, {293, 182.6},   {289, 177.3},
           {284.6, 170.8}, {278.7, 167},   {275.5, 161.4}, {273, 149}});
const auto fringe =
    shape({{256, 30},      {382, 30},      {382, 90},      {380.5, 102},   {382.8, 128}, {372, 134},
           {368, 149},     {358, 162},     {351.5, 166.1}, {355, 156},     {358, 149},   {359.3, 140},
           {359.5, 133.5}, {356, 134.2},   {352, 129.3},   {349, 125.5},   {351.4, 135}, {346, 128},
           {343, 120},     {333.6, 102},   {333.5, 119},   {331.6, 128.6}, {330, 136},   {326.5, 141.6},
           {326, 132},     {325, 136.5},   {323, 140},     {320, 143},     {315, 141.5}, {311, 137.1},
           {306, 126},     {304.6, 117},   {304, 103},     {301, 116},     {301.8, 135}, {297.3, 131},
           {295.5, 116},   {293.9, 124.8}, {292.5, 135},   {288, 135},     {288, 124.2}, {284.3, 136.7},
           {282, 137},     {280, 130.7},   {280.8, 147},   {284, 157.7},   {290, 165},   {284, 163.7},
           {268, 153},     {262, 136},     {263.5, 103},   {262, 89}});
const auto leftLock = shape({{217, 90},
                             {270, 90},
                             {270, 143},
                             {268, 148},
                             {269, 161},
                             {271.8, 181},
                             {278.6, 197},
                             {289, 217.4},
                             {260, 218.1},
                             {215, 210}});
const auto rightLock =
    shape({{378, 90}, {420, 90}, {420, 217}, {355, 217}, {363, 200}, {369, 185}, {373, 166}, {378, 151}});
const auto back =
    shape({{251, 146}, {256, 107}, {262, 88},  {272, 72},  {286, 62},  {298, 55},  {319, 51},
           {347, 57},  {364, 70},  {376, 85},  {386, 104}, {392, 155}, {384, 184}, {368, 208},
           {359, 218}, {339, 217}, {339, 179}, {300, 179}, {300, 218}, {278, 217}, {258, 186}});

QRgb skin(int x, int y) {
    // Под чёлкой оставляем продолжение тени. Чуть теплее у висков.
    const double side = std::clamp(std::abs(x - 320) / 43., 0., 1.);
    const auto temple = eyelids::paint(qRgb(255, 212, 195), qRgb(247, 181, 158), side * side);
    return eyelids::paint(temple, qRgb(205, 119, 102), .32 * eyelids::step(145, 102, y));
}

using Plates = std::array<QImage, Count>;

// Полупрозрачные концы волос пересекают верхнее веко.
// Вычитаем их из глаза, чтобы при открытии сохранить исходную линию.
void splitLash(Plates &plates, int x, int y, QRgb pixel) {
    auto strand = [&](double center, double slope, double width, QRgb color) {
        const double dist = std::abs(x - center - (y - 134) * slope);
        const double a = eyelids::step(width + .55, width - .55, dist) * (y == 134 ? .8 : .34);
        if (a < .005)
            return;
        auto ink = [&](int v, int c) { return std::clamp(qRound(a * c), v - (255 - qRound(a * 255)), v); };
        const QRgb front = qRgba(ink(qRed(pixel), qRed(color)), ink(qGreen(pixel), qGreen(color)),
                                 ink(qBlue(pixel), qBlue(color)), qRound(a * 255));
        auto residual = [&](int v, int c) { return qRound((v - c) * 255. / (255 - qAlpha(front))); };
        plates[Bangs].setPixel(x, y, front);
        plates[Eyes].setPixel(x, y,
                              qRgb(residual(qRed(pixel), qRed(front)),
                                   residual(qGreen(pixel), qGreen(front)),
                                   residual(qBlue(pixel), qBlue(front))));
    };
    strand(290.35, -.35, 1.35 - .51 * (y - 134), qRgb(99, 64, 77));
    strand(300.03, .38, .91 - .42 * (y - 134), qRgb(98, 59, 70));
    strand(350.45, .32, .54 - .26 * (y - 134), qRgb(82, 46, 55));
}

// Вычитаем примесь кожи из пикселей полупрозрачного края.
QRgb removeSkin(QRgb pixel, QRgb base) {
    double a = std::clamp((qRed(base) - qRed(pixel)) / 113., .06, 1.);
    auto minimum = [](int b, int c) {
        return c > b ? (c - b) / std::max(1., 255. - b) : (b - c) / std::max(1., double(b));
    };
    a = std::max({a, minimum(qRed(base), qRed(pixel)), minimum(qGreen(base), qGreen(pixel)),
                  minimum(qBlue(base), qBlue(pixel))});
    auto unmix = [a](int v, int b) {
        return std::clamp(int(std::lround(v - (1 - a) * b)), 0, qRound(a * 255));
    };
    return qRgba(unmix(qRed(pixel), qRed(base)), unmix(qGreen(pixel), qGreen(base)),
                 unmix(qBlue(pixel), qBlue(base)), qRound(a * 255));
}

void split(const QImage &source, const QDir &out) {
    Plates plates;
    for (auto &plate : plates) {
        plate = QImage(source.size(), QImage::Format_ARGB32_Premultiplied);
        plate.fill(0);
    }
    for (int y = 26; y < 219; y++)
        for (int x = 217; x < 420; x++) {
            const QPointF p(x + .5, y + .5);
            auto pixel = source.pixel(x, y);
            if (!qAlpha(pixel))
                continue;
            const bool isLeftEar = earL.contains(p), isRightEar = earR.contains(p);
            const bool chin = y >= 187 && y <= 199 && x >= 301 && x <= 338 && qRed(pixel) < 190;
            const bool onFace = jaw.contains(p) || chin;
            const bool inBack = back.contains(p) || (y >= 91 && y < 100 && x >= 256 && x <= 383);
            const bool left = leftLock.contains(p), right = rightLock.contains(p);
            // Несколько кончиков касаются ресниц. Они двигаются вместе
            // с чёлкой, в том числе поверх закрытых век.
            const bool tip =
                (y == 133 && ((x >= 289 && x <= 292) || x == 299 || x == 300 || x == 349 || x == 350)) ||
                (y == 135 && x == 283);
            const bool eye = !tip && (eyelids::eyes[0].includes(x, y) || eyelids::eyes[1].includes(x, y));
            const bool isBangs = fringe.contains(p);
            constexpr int lo[] = {298, 298, 298, 297, 297, 296, 295, 295, 292, 290};
            constexpr int hi[] = {341, 341, 342, 342, 342, 344, 346, 347, 348, 349};
            // Покрытие под шеей нужно при изменении ракурса и качании волос.
            if (y >= 175 && y <= 202 - std::min(x - 299, 340 - x) && x >= 299 && x <= 340)
                plates[Back].setPixel(x, y, qRgb(79, 54, 79));
            if (y >= 185 && x >= (y < 209 ? 299 : lo[y - 209]) && x <= (y < 209 ? 340 : hi[y - 209]) &&
                !onFace)
                continue;

            // Граница чёлки идёт по реальному контрасту у лба. Не переносим
            // на прядь пиксели щёк и кончиков бровей за прядью.
            bool wisp = isBangs;
            if (onFace && y <= 165 && (x <= 367 || (y <= 132 && x <= 373))) {
                const bool brow = (y >= 120 && y <= 126 && (x < 309 || x > 330));
                if (!brow && (x < 365 || y < 130)) {
                    const int red = qRed(pixel), blue = qBlue(pixel);
                    if (red < 188 && red - blue < 61 && y < 165)
                        wisp = true;
                    if (red > 216 && red - blue > 42)
                        wisp = false;
                }
            }
            if (tip || (x >= 310 && x <= 330 && y >= 126 && y <= 142 && qRed(pixel) < 225))
                wisp = true;
            int part = Back;
            if (isLeftEar || isRightEar)
                part = isLeftEar ? EarL : EarR;
            else if (eye)
                part = Eyes;
            else if (wisp || y < 91)
                part = Bangs;
            else if (left || right)
                part = left ? LockL : LockR;
            else if (onFace)
                part = Face;
            plates[part].setPixel(x, y, pixel);
            if (part == Eyes || (onFace && part == Bangs)) {
                auto base = skin(x, y);
                // У висков под чёлкой продолжаются боковые пряди.
                if (part == Bangs && y >= 129 && (x < 277 || x >= 359))
                    base = pixel;
                if (part == Eyes && (y == 134 || y == 135))
                    splitLash(plates, x, y, pixel);
                plates[Face].setPixel(x, y, base);
                if (part == Bangs && pixel != base && qRed(pixel) > 129 && x > 277 && x <= 360 && y > 100) {
                    plates[Bangs].setPixel(x, y, removeSkin(pixel, base));
                }
            }
            // Продолжаем подложку боба на закрытых участках. У корня пряди
            // сохраняем направление штрихов и запас на смещение вбок.
            if (inBack && part != Back && qAlpha(pixel) == 255) {
                const auto shade = qRgb(84, 57, 82);
                auto color = part == LockL || part == LockR ? pixel : shade;
                if (part == Face && y > 131 && std::abs(x - 320) > 29) {
                    int edge = x < 320 ? 259 + (y - 131) / 6 : 383 - (y - 131) / 6;
                    color = eyelids::paint(shade, source.pixel(edge + x % 5 - 2, y), .60);
                }
                if (part == Bangs && x < 272 && y > 87)
                    color = pixel;
                if (part == Bangs && x > 376 && y > 128)
                    color = pixel;
                plates[Back].setPixel(x, y, color);
            }
            // Шесть пикселей допуска между основанием уха и чёлкой.
            for (int i = 0; i < 2; i++) {
                bool offset = (i ? earR : earL).contains(p + QPointF(i ? 5 : -5, -6));
                if (offset && part == Bangs && inBack && y > 55 && y < 98 && qAlpha(pixel) == 255)
                    plates[i ? EarR : EarL].setPixel(x, y, i ? qRgb(101, 70, 98) : qRgb(99, 65, 91));
            }
        }
    // Прижатые ушки открывают дугу пробора. Продолжаем штрихи чёлки
    // под их основаниями и сводим контур к внешней части висков.
    for (int x = 256; x <= 383; ++x) {
        const double u = std::abs(x - 319.5) / 65.;
        double outline = 51.7 + 48 * (1 - std::sqrt(1 - u * u));
        for (int y = int(outline); y < 91; ++y) {
            if (qAlpha(plates[Bangs].pixel(x, y)) > 0) {
                if (y > 55 && y < 90 && std::abs(x-320) > 23)
                    plates[Back].setPixel(x, y, qRgb(78, 52, 80));
                continue;
            }
            auto v = plates[Bangs].pixel(x, std::min(90, y + 8));
            auto base = qAlpha(v) == 255 ? v : qRgb(92, 62, 89);
            if (y > 84 && qAlpha(plates[Back].pixel(x, y)) == 255)
                continue;
            const double t = std::clamp((y - outline) / 2., 0., 1.);
            plates[Back].setPixel(x, y, eyelids::paint(qRgb(45, 27, 54), base, t));
        }
    }
    for (int i = 0; i < Count; i++) {
        auto path = out.filePath(QString::fromLatin1(names[i]) + ".png");
        if (!plates[i].save(path))
            throw std::runtime_error(path.toStdString());
    }
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 2;
    QImage original(argv[1]);
    if (original.size() != QSize(640, 1080) || !original.hasAlphaChannel())
        return 3;
    if (!QDir().mkpath(argv[2]))
        return 4;
    split(original.convertToFormat(QImage::Format_ARGB32_Premultiplied), QDir(argv[2]));
}
