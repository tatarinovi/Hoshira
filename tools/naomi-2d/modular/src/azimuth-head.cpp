// Восемь проекций головы в системе координат фронтального рига.
// Отделяем подбородок от шеи, сохраняя пряди, которые её перекрывают.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPolygonF>
#include <algorithm>
#include <array>
#include <cmath>
#include <stdexcept>

namespace {
struct View {
    int axis, top;
    QRect eyes, pins;
    QPolygonF neck;
};

// Оси вращения проходят через шею. Углы и контуры в пикселях листа 0°…180°.
const std::array<View, 5> views{
    {{320,
      6,
      {279, 130, 81, 26},
      {360, 92, 21, 42},
      {{299, 187},
       {307, 193},
       {316, 198},
       {320, 199.5},
       {324, 198},
       {335, 191},
       {340, 187},
       {344, 203},
       {350, 218},
       {287, 218},
       {298, 207}}},
     {872,
      6,
      {867, 131, 67, 26},
      {934, 95, 13, 39},
      {{857, 173},
       {865, 175},
       {870, 181},
       {877, 186},
       {885, 191},
       {896, 195},
       {900, 217},
       {845, 217},
       {850, 203}}},
     {1245,
      5,
      {1270, 132, 30, 26},
      {},
      {{1222, 191}, {1256, 181}, {1264, 186}, {1278, 192}, {1276, 201}, {1271, 217}, {1216, 217}}},
     {1706, 10, {}, {}, {{1681, 206}, {1733, 205}, {1733, 220}, {1679, 220}}},
     {2290, 10, {}, {}, {{2259, 207}, {2320, 207}, {2320, 220}, {2259, 220}}}}};

// Белые блики на мехе и заколках должны остаться непрозрачными.
// Считаем кромкой только соседей фона или узких просветов в волосах.
bool border(const QImage &sheet, int x, int y) {
    for (int v = y - 1; v <= y + 1; ++v)
        for (int u = x - 1; u <= x + 1; ++u) {
            auto c = sheet.pixel(u, v);
            if (qGreen(c) > 192 && qGreen(c) + 15 > qRed(c) && qBlue(c) + 3 > qRed(c))
                return true;
        }
    return false;
}

// Убираем голубой фон и тёплую примесь шеи в полупрозрачной кромке.
QImage extract(const QImage &sheet, int i) {
    auto &v = views[i];
    QImage tex(420, 1044, QImage::Format_ARGB32);
    tex.fill(0);
    const auto bg = sheet.pixel(v.axis - 115, 110);
    for (int y = 26; y <= (i < 3 ? 216 : 219); ++y)
        for (int x = v.axis - 100; x < v.axis + 100; ++x) {
            auto c = sheet.pixel(x, y);
            int r = qRed(c), g = qGreen(c), b = qBlue(c);
            bool neck = y >= 173 && v.neck.containsPoint({x + .5, y + .5}, Qt::OddEvenFill);
            if (neck && r > b + 7) {
                // За головой часто виден только край тени от пряди.
                double a = std::clamp(std::min((68. - (r - b)) / 56., (193. - r) / 78.), 0., 1.);
                // В профиль и в три четверти низ щеки уходит выше края
                // туловища. Доводим родную тень до перекрытия на шее.
                if ((i == 1 || i == 2) && y - v.top < 204) {
                    double t = std::clamp((204. - y + v.top) / (i == 1 ? 10. : 4.), 0., 1.);
                    a = std::lerp(a, 1., t * t * (3. - 2. * t));
                    c = qRgba(r, g, b, qRound(255 * a));
                } else
                    c = qRgba(86, 55, 80, qRound(255 * a));
            } else if (!v.eyes.contains(x, y) && (!v.pins.contains(x, y) || g + 22 > r) && g > 84 &&
                       b > r - 12 && g + 34 > r &&
                       (border(sheet, x, y) || (g > 139 && b > r + 4) || (g > 154 && y > 95))) {
                double coverage = (qGreen(bg) - g) / (qGreen(bg) - 51.);
                c = coverage < .045 ? 0 : qRgba(74, 51, 79, qRound(255 * coverage));
            }
            tex.setPixel(x - v.axis + 210, y - v.top, c);
        }
    // Убираем одиночные точки, заметные на тёмном фоне.
    for (int y = 24; y < 216; ++y)
        for (int x = 110; x < 310; ++x) {
            int alpha = qAlpha(tex.pixel(x, y));
            if (alpha == 0 || alpha > 52)
                continue;
            int neighbor = 0;
            for (int v = y - 1; v <= y + 1; ++v)
                for (int u = x - 1; u <= x + 1; ++u)
                    if (u != x || v != y)
                        neighbor = std::max(neighbor, qAlpha(tex.pixel(u, v)));
            if (neighbor < 24)
                tex.setPixel(x, y, 0);
        }
    return tex;
}

// В отражённом ракурсе 45° убираем дальние заколки, продолжая
// дугу и штриховку соседней пряди до исходного внешнего контура.
void clearClips(QImage &head) {
    for (int y = 88; y <= 127; ++y) {
        int edge = 290;
        while (edge > 270 && qAlpha(head.pixel(edge, y)) < 162)
            --edge;
        int start = y < 109 ? 273 : 274;
        auto shade = head.pixel(269, std::clamp(y, 90, 110));
        for (int x = start; x <= std::min(edge, 284); ++x) {
            double f = .85 + .10 * std::cos((x - start + .18 * (128 - y)) * .62) -
                       .41 * std::max(0., 1. - (edge - x) * .6);
            auto val = [&](int v) { return qRound(v * f); };
            head.setPixel(x, y,
                          qRgba(val(qRed(shade)), val(qGreen(shade)), val(qBlue(shade)),
                                x < edge ? 255 : qAlpha(head.pixel(x, y))));
        }
    }
}

// Уши имеют собственные корни. У дальней стороны видна только часть
// треугольника над чёлкой. Продолжаем цвет волос под кромкой меха.
void ears(QImage &head, const QImage &hair, int k, const QDir &out) {
    struct Pair {
        QPolygonF left, right;
    };
    static const Pair ears[5] = {
        {{{128, 18}, {191, 18}, {189, 51}, {175, 59}, {163, 72}, {150, 95}, {129, 88}},
         {{232, 18}, {287, 18}, {289, 91}, {271, 94}, {258, 72}, {244, 58}, {229, 50}}},
        {{{138, 18}, {207, 18}, {205, 52}, {192, 69}, {169, 95}, {157, 82}, {157, 63}, {143, 63}},
         {{228, 18}, {294, 18}, {291, 81}, {269, 84}, {260, 66}, {244, 55}, {233, 49}}},
        {{{176, 18}, {231, 18}, {231, 67}, {220, 83}, {210, 84}, {199, 94}, {187, 78}, {189, 62}, {196, 47}},
         {{231, 18}, {272, 18}, {268, 61}, {249, 61}, {237, 55}, {231, 54}}},
        {{{155, 18}, {218, 18}, {209, 48}, {193, 54}, {178, 65}, {162, 65}},
         {{222, 18}, {280, 18}, {288, 85}, {271, 75}, {260, 89}, {246, 65}, {230, 55}, {229, 48}}},
        {{{128, 18}, {191, 18}, {191, 47}, {175, 55}, {162, 66}, {150, 83}, {136, 86}},
         {{231, 18}, {288, 18}, {288, 86}, {270, 83}, {257, 66}, {245, 55}, {229, 47}}}};
    int view = std::min(k, 8 - k);
    auto pix = head;
    QImage parts[2];
    for (int j = 0; j < 2; j++) {
        auto &part = parts[j];
        part = QImage(head.size(), head.format());
        part.fill(0);
        const auto &path = j ? ears[view].right : ears[view].left;
        for (int x = 115; x < 310; x++) {
            for (int y = 18; y <= 95; y++) {
                if (!path.containsPoint({x + .5, y + .5}, Qt::OddEvenFill))
                    continue;
                auto c = pix.pixel(x, y);
                part.setPixel(x, y, c);
                head.setPixel(x, y, 0);
            }
        }
        bool left = (j == 0) != (view > 2);
        if (k > 4) {
            part = part.flipped(Qt::Horizontal);
            left = !left;
        }
        if (!part.save(out.filePath(QString(left ? "earL_%1.png" : "earR_%1.png").arg(k))))
            throw std::runtime_error("Не удалось сохранить ухо");
    }
    // Rebuild the hair under each ear from the matching angle on the
    // second sheet. Fit the texture to the skull before mirroring and
    // keep the original face and hair parting.
    struct Crown {
        double mid, top, radius, rise, donorX, tint;
    };
    const Crown crowns[] = {{210, 42.5, 68, 71, 229, 70}, {212, 44, 71, 74, 561, 74},
                            {210, 45, 75, 77, 900, 77}, {216, 46, 67, 74, 1204, 104},
                            {210, 43, 65, 72, 1540, 103}};
    const auto &d = crowns[view];
    const auto strands = head;
    for (int x = 130; x < 290; ++x) {
        const double u = (x + .5 - d.mid) / d.radius;
        if (std::abs(u) >= 1)
            continue;
        const double edge = d.top + d.rise * (1 - std::sqrt(1 - u * u));
        const int tx = qRound(d.donorX + (view == 0 || view == 4 ? 1 : -1) * 42 * u);
        for (int y = int(edge); y < 98; ++y) {
            if (qAlpha(head.pixel(x, y)) > 0 || qAlpha(pix.pixel(x, y)) < 48)
                continue;
            const int ty = qRound(15 + .58 * (y - d.top));
            const double grain = std::clamp(qGreen(hair.pixel(tx, ty)) - 52, -22, 14);
            const auto distance = (y + .5 - edge) * std::sqrt(1 - u * u);
            const auto cover = std::clamp(distance + .5, 0., 1.);
            const auto light = std::clamp((distance - .6) * .73, 0., 1.);
            double shade = d.tint + grain, weight = 1;
            for (int j = -7; j <= 7; ++j)
                for (int i = -7; i <= 7; ++i) {
                    auto c = strands.pixel(x + i, y + j);
                    // Match adjacent strands without sampling highlights on the pins.
                    if (qAlpha(c) < 225 || qGreen(c) > 137)
                        continue;
                    const double w = 3. / std::pow(.3 + i * i + j * j, 1.3);
                    shade += qGreen(c) * w;
                    weight += w;
                }
            const int g = qRound(std::lerp(30., shade / weight, light));
            head.setPixel(x, y, qRgba(g + 29, g, g + 31, qRound(255 * cover)));
        }
    }
}

// Одна пара заколок на правом виске во всех проекциях.
QImage pins(const QImage &front, int i) {
    QImage head(front.size(), front.format());
    head.fill(0);
    QPainter painter(&head);
    painter.setRenderHint(QPainter::SmoothPixmapTransform);
    struct Mount {
        double scale;
        QPointF spots[2];
    };
    const Mount anchors[] = {{1., {{260, 97.5}, {263, 117.5}}}, {.53, {{278, 97}, {280, 117}}},
                             {0., {{285, 97}, {285, 117}}},     {0., {{274, 97}, {274, 117}}},
                             {0., {{154, 97}, {151, 117}}},     {.47, {{151, 96}, {147, 115}}},
                             {.88, {{175, 98}, {174, 117}}},    {1.12, {{213, 97}, {210, 117}}}};
    const auto &[scale, spots] = anchors[i];
    if (!scale)
        return head;
    for (int j = 0; j < 2; ++j) {
        const auto piece = front.copy(j ? 252 : 249, j ? 106 : 86, 22, 23);
        QImage clip(piece.size(), QImage::Format_ARGB32);
        clip.fill(0);
        for (int y = 0; y < 23; ++y)
            for (int x = 0; x < 22; ++x) {
                double dx = x - (j ? 10.2 : 10.9) - (j ? .05 : .15) * (y - 10.7);
                double h = std::abs(dx) / (j ? 7.5 : 8.7) + std::abs(y - 10.7) / 10.7;
                auto c = piece.pixel(x, y);
                auto a = std::clamp((1.16 - h) * 6., 0., 1.) * std::clamp((h - .24) * 7., 0., 1.);
                clip.setPixel(x, y, qRgba(qRed(c), qGreen(c), qBlue(c), qRound(255 * a)));
            }
        painter.drawImage(QRectF(spots[j].x() - 11 * scale, spots[j].y() - 11.5, 22 * scale, 23), clip);
    }
    painter.end();
    return head;
}

void removePins(QImage &head) {
    const auto src = head;
    for (int y = 85; y <= 130; ++y) {
        int a = y <= 106 ? 250 : 254, b = y <= 106 ? 269 : 271;
        for (int x = a; x <= b; ++x) {
            auto l = src.pixel(a - 1, y), r = src.pixel(b + 1, y);
            auto f = [&](int v, int u) {
                return qRound(std::lerp(double(v), double(u), double(x - a + 1) / (b - a + 2)));
            };
            head.setPixel(x, y, qRgb(f(qRed(l), qRed(r)), f(qGreen(l), qGreen(r)), f(qBlue(l), qBlue(r))));
        }
    }
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 4)
        return 2;
    QImage sheet(argv[1]);
    if (sheet.size() != QSize(2610, 1152) || !QDir().mkpath(argv[2]))
        return 1;
    QImage hair(argv[3]);
    if (hair.size() != QSize(1774, 887))
        return 1;
    auto front = extract(sheet, 0);
    for (int i = 0; i < 8; ++i) {
        auto head = i == 0 ? front : extract(sheet, std::min(i, 8 - i));
        ears(head, hair, i, QDir(argv[2]));
        if (!i)
            removePins(head);
        if (i == 1 || i == 7)
            clearClips(head);
        if (i > 4)
            head = head.flipped(Qt::Horizontal);
        if (!pins(front, i).save(QDir(argv[2]).filePath(QString("pins_%1.png").arg(i))))
            return 1;
        if (!head.save(QDir(argv[2]).filePath(QString("head_%1.png").arg(i))))
            return 1;
    }
    return 0;
}
