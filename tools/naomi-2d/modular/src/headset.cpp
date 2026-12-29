// Контуры в пикселях headset.png. Источник чашек на шее — первый кадр,
// удерживающих кистей — четвёртый, оголовья и надетых чашек — пятый.
#include "mesh.h"
#include <QDir>
#include <QPainterPath>

namespace {
using namespace naomi;
using Path = QPainterPath;
constexpr int aa = 4;

QRgb color(QRgb c, bool line, bool hand, double y, double axis) {
    if (!hand) {
        // Убираем фоновый сиреневый матт, сохраняя блики и полумесяцы.
        if (line || (qGreen(c) > 112 && qRed(c) - qGreen(c) < 27) || qRed(c) > qBlue(c) + 5)
            return qRgb(23, 12, 32);
        return c;
    }
    if (y < 213 && (line || qRed(c) < 125 || qRed(c) < qBlue(c) + 15))
        return qRgb(103, 58, 51);
    const auto offset = qRound(8 * smooth(106, 242, qRed(c)));
    c = qRgb(qRed(c), std::min(255, qGreen(c) + offset), std::min(255, qBlue(c) + offset));
    // В месте среза сводим тон и тени с кистями и предплечьями базового тела.
    const auto shadow = smooth(7, 14, std::abs(axis)) * (axis > 0 ? .6 : 1.);
    QRgb skin = qRgb(254 - qRound(12 * shadow), 212 - qRound(26 * shadow), 194 - qRound(28 * shadow));
    return interpolate(c, skin, qRound(256 * smooth(189, 204, y)));
}

struct Cut {
    QImage source;
    QDir out;

    template <typename F> void extract(const QString &name, const Path &contour, F uv, int hand = 0) const {
        QRect span = contour.boundingRect().adjusted(-3, -3, 3, 3).toAlignedRect();
        QImage mask = clearImage(span.size() * aa);
        {
            QPainter p(&mask);
            p.scale(aa, aa);
            p.translate(-span.x(), -span.y());
            p.setBrush(Qt::white);
            p.setPen(QPen(Qt::black, hand ? 1.54 : 1.57, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
            p.drawPath(contour);
        }
        QImage image = clearImage({640, 1080});
        for (int y = 36; y < 305; ++y)
            for (int x = 201; x < 439; ++x) {
                int r = 0, g = 0, b = 0, n = 0;
                for (int j = 0; j < aa; ++j)
                    for (int i = 0; i < aa; ++i) {
                        const double u = x + (i + .5) / aa, v = y + (j + .5) / aa;
                        const Point p = uv(u, v);
                        const int mx = int((p.x - span.x()) * aa), my = int((p.y - span.y()) * aa);
                        if (!mask.valid(mx, my))
                            continue;
                        QRgb m = mask.pixel(mx, my);
                        if (!qAlpha(m))
                            continue;
                        QRgb c =
                            color(source.pixel(int(p.x), int(p.y)), !qRed(m), hand, v, hand * (u - 320) - 69);
                        r += qRed(c);
                        g += qGreen(c);
                        b += qBlue(c);
                        n++;
                    }
                if (n) {
                    auto avg = [](int v) { return (v + aa * aa / 2) / (aa * aa); };
                    image.setPixel(x, y, qRgba(avg(r), avg(g), avg(b), avg(n * 255)));
                }
            }
        if (!image.save(out.filePath(name + ".png")))
            throw std::runtime_error("Не удалось записать слой наушников");
    }

    void neck() const {
        Path l, r;
        l.moveTo(178, 465);
        l.quadTo(176, 482, 152.5, 496);
        l.lineTo(152, 518.8);
        l.cubicTo(186, 514, 218, 542, 218, 581);
        l.cubicTo(218, 615, 193, 644.8, 160, 644.8);
        l.cubicTo(127.2, 644.8, 102.3, 615, 102.3, 582.3);
        l.quadTo(101.7, 550.2, 128.3, 530.7);
        l.lineTo(127.2, 522.5);
        l.quadTo(120, 506.2, 130, 481);
        l.quadTo(134, 470.5, 140.2, 465);
        l.quadTo(160, 448.5, 178, 465);
        l.closeSubpath();

        r.moveTo(260.4, 465);
        r.quadTo(260.4, 481, 280, 495.5);
        r.lineTo(280.5, 518.5);
        r.cubicTo(246.1, 514, 217.2, 543, 217.2, 581);
        r.cubicTo(217.2, 615, 240, 644.8, 273.5, 644.8);
        r.cubicTo(306.5, 644.8, 331.6, 614.6, 331.6, 582.3);
        r.quadTo(331.6, 550.2, 304.5, 530.7);
        r.lineTo(305.2, 522.5);
        r.quadTo(312, 504.2, 302.2, 480);
        r.quadTo(294, 455.7, 280.5, 455.7);
        r.quadTo(271.4, 460.6, 260.4, 465);
        r.closeSubpath();
        auto uv = [](double x, double y) -> Point {
            return {216.8 + (x - 320) / .494, 581 + (y - 264) / .47};
        };
        extract("neck_l", l, uv);
        extract("neck_r", r, uv);
    }

    void worn() const {
        Path b;
        b.moveTo(1634.8, 288);
        b.lineTo(1640.8, 259.6);
        b.quadTo(1636, 259, 1642.5, 231);
        b.cubicTo(1656, 166.5, 1716.5, 114.6, 1781.5, 114.6);
        b.cubicTo(1849.2, 114.6, 1907.3, 166.6, 1919.8, 231);
        b.quadTo(1926.5, 259.5, 1922.5, 259.6);
        b.lineTo(1928.5, 288);
        b.lineTo(1911.8, 281);
        b.lineTo(1908.9, 260);
        b.quadTo(1906.8, 256, 1904, 238);
        b.cubicTo(1888.7, 179.7, 1839.4, 139.2, 1781.5, 139.2);
        b.cubicTo(1724.8, 139.2, 1675, 181.1, 1660, 238);
        b.lineTo(1654.8, 260);
        b.lineTo(1652.3, 281);
        b.closeSubpath();
        extract("band", b, [](double x, double y) -> Point {
            const double t = std::clamp((y - 44) / 81., 0., 1.);
            return {1781.5 + (x - 320) / .537, 114.6 + (y - 44 - 24 * t * (1 - t)) / .472};
        });
        Path l, r;
        l.moveTo(1662, 269.3);
        l.cubicTo(1679, 266.6, 1684.5, 322, 1696.6, 382.8);
        l.quadTo(1700.2, 404, 1673.2, 401.5);
        l.cubicTo(1643.8, 400.5, 1623.2, 366.4, 1622.9, 330);
        l.quadTo(1622, 299, 1635.2, 283.6);
        l.quadTo(1643.4, 276, 1662, 269.3);
        l.closeSubpath();

        r.moveTo(1904, 270.7);
        r.cubicTo(1887.4, 264, 1884.1, 322, 1874.6, 390);
        r.quadTo(1873.5, 400, 1881, 401);
        r.cubicTo(1912, 403, 1938.5, 365, 1938.5, 326.6);
        r.quadTo(1939, 299, 1927.5, 283.4);
        r.quadTo(1920, 277, 1904, 270.7);
        r.closeSubpath();

        extract("worn_l", l,
                [](double x, double y) -> Point { return {1660 + (x - 252) / .53, 335 + (y - 147) / .473}; });
        extract("worn_r", r, [](double x, double y) -> Point {
            // Над верхом чашки оставляем видимыми оба ромба заколки.
            double slide = 2.75 * smooth(155, 117, y);
            return {1905 + (x - 388 - slide) / .53, 335 + (y - 147) / .473};
        });
    }

    void hands() const {
        Path l, r;
        l.moveTo(1233, 488);
        l.quadTo(1237, 469, 1235.8, 465);
        l.cubicTo(1234.9, 454, 1221, 429.8, 1210.8, 411.5);
        l.cubicTo(1207.5, 404.5, 1209.7, 397, 1206.9, 389);
        l.lineTo(1199.8, 359.5);
        l.quadTo(1199.4, 357, 1203.1, 348);
        l.lineTo(1207.7, 333.5);
        l.quadTo(1214.5, 320.3, 1216.3, 312.3);
        l.cubicTo(1218, 306.1, 1228, 307.7, 1224.2, 325.7);
        l.lineTo(1230.9, 313.4);
        l.cubicTo(1234.4, 306.4, 1245, 317.5, 1235.5, 333.1);
        l.quadTo(1230.5, 340, 1226.6, 359.1);
        l.lineTo(1230.7, 377);
        l.lineTo(1231.9, 365.4);
        l.quadTo(1237.8, 350.2, 1243.7, 342.3);
        l.quadTo(1248.3, 338, 1250.3, 331.5);
        l.cubicTo(1252.6, 325.8, 1259.8, 333.5, 1254.6, 344.2);
        l.quadTo(1248.8, 355.2, 1245.4, 368.3);
        l.lineTo(1247.4, 389.6);
        l.cubicTo(1260, 413, 1285, 434, 1279.1, 460);
        l.quadTo(1276.6, 470, 1274.8, 488);
        l.closeSubpath();

        r.moveTo(1498.6, 484);
        r.quadTo(1496, 469, 1493.7, 461);
        r.cubicTo(1486.6, 434, 1511, 416, 1521.1, 387.2);
        r.lineTo(1521.9, 365.3);
        r.quadTo(1520.5, 358.5, 1512.6, 345);
        r.cubicTo(1507.3, 333, 1514.8, 323.8, 1517.4, 330.5);
        r.quadTo(1520.3, 338.4, 1524, 341.8);
        r.quadTo(1529.1, 346.1, 1536.2, 363.2);
        r.lineTo(1537.7, 378.8);
        r.lineTo(1540.7, 357.4);
        r.quadTo(1534.4, 335.2, 1528.8, 327);
        r.cubicTo(1522.5, 316.4, 1527.8, 298.3, 1534.9, 309.4);
        r.lineTo(1540.3, 320.5);
        r.cubicTo(1536.8, 304.7, 1543.2, 299, 1547.3, 311.4);
        r.quadTo(1550.2, 319.4, 1556.6, 329.2);
        r.lineTo(1565.4, 351.4);
        r.quadTo(1566.3, 355, 1565.5, 358.3);
        r.quadTo(1560.5, 388.4, 1562, 399.4);
        r.cubicTo(1563.4, 408.4, 1541.3, 444.8, 1537.9, 464);
        r.quadTo(1537.9, 473, 1541.4, 484);
        r.closeSubpath();

        // По оси каждого предплечья припуск в 9 px, центр среза на y=205.
        for (int side : {-1, 1}) {
            extract(
                side < 0 ? "hold_l" : "hold_r", side < 0 ? l : r,
                [side](double x, double y) -> Point {
                    double width = .52 + (side < 0 ? .153 : .127) * smooth(168, 204, y);
                    double center = side < 0 ? 1256.9 : 1516.1;
                    center -= (side < 0 ? 8.25 : .8) * smooth(189, 148, y);
                    center += side * (side < 0 ? 3. : 3.9) * smooth(205, 214, y);
                    return {center + (x - 320 - side * 69) / width,
                            (side < 0 ? 468. : 464.) + (y - 205) / .46};
                },
                side);
        }
    }
};
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 1;
    Cut cut{QImage(argv[1]), QDir(argv[2])};
    if (cut.source.size() != QSize(1983, 793) || !cut.out.mkpath("."))
        return 2;
    cut.neck();
    cut.worn();
    cut.hands();
}
