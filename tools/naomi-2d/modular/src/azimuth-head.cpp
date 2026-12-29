// Восемь проекций головы в системе координат фронтального рига.
// Отделяем подбородок от шеи, сохраняя пряди, которые её перекрывают.
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QPolygonF>
#include <algorithm>
#include <array>
#include <cmath>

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

// Возвращаем оригинальные ромбы на один и тот же физический висок.
// Проекция укорачивает их по горизонтали ближе к силуэту.
void clips(QImage &head, const QImage &front, int i) {
    QPainter painter(&head);
    painter.setRenderHint(QPainter::SmoothPixmapTransform);
    struct Mount {
        double scale;
        QPointF spots[2];
    };
    const Mount anchors[] = {
        {.47, {{151, 96}, {147, 115}}}, {.88, {{175, 98}, {174, 117}}}, {1.12, {{213, 97}, {210, 117}}}};
    const auto &[scale, spots] = anchors[i - 5];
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
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 2;
    QImage sheet(argv[1]);
    if (sheet.size() != QSize(2610, 1152) || !QDir().mkpath(argv[2]))
        return 1;
    auto front = extract(sheet, 0);
    for (int i = 0; i < 8; ++i) {
        auto head = i == 0 ? front : extract(sheet, std::min(i, 8 - i));
        if (i > 4) {
            if (i == 7)
                clearClips(head);
            head = head.transformed(QTransform::fromScale(-1., 1.));
            clips(head, front, i);
        }
        if (!head.save(QDir(argv[2]).filePath(QString("head_%1.png").arg(i))))
            return 1;
    }
    return 0;
}
