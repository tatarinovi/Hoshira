// Координаты швов на трёх исходных листах. L / R — стороны экрана
// во фронтальном виде, при повороте имена не меняются.
#include "rig.h"

namespace {
using namespace naomi;
constexpr QSize sheet{1774, 887}, size{420, 1044};
struct Row {
    double y, left, right;
};
using Strip = std::vector<Row>;

struct View {
    double neck, waist, ankle;
    Strip left, right, fill;
};
struct Span {
    double left, right;
    bool contains(double x) const { return left <= x && x < right; }
};
Span limits(const Strip &strip, double y) {
    if (strip.empty() || y < strip.front().y || y > strip.back().y)
        return {};
    Row a = strip.front();
    for (auto b : strip) {
        if (b.y >= y) {
            const double t = b.y > a.y ? (y - a.y) / (b.y - a.y) : 0.;
            return {std::lerp(a.left, b.left, t), std::lerp(a.right, b.right, t)};
        }
        a = b;
    }
    return {};
}

View seams(int angle, bool iris) {
    // Каждое сечение задаёт вертикаль и две границы в пикселях листа.
    // Третья полоса — форма туловища за перекрывающими его руками.
    if (iris) {
        switch (angle) {
        case 1:
            return {563,
                    554,
                    561,
                    {{164, 470, 513},
                     {191, 467, 505},
                     {225, 457, 499},
                     {260, 440, 497},
                     {301, 433, 491},
                     {349, 431, 481},
                     {389, 435, 470},
                     {419, 436, 466},
                     {436, 438, 465},
                     {444, 442, 473},
                     {462, 443, 478}},
                    {{163, 600, 676},
                     {191, 595, 681},
                     {223, 592, 690},
                     {265, 594, 696},
                     {312, 595, 698},
                     {350, 596, 698},
                     {382, 602, 692},
                     {388, 608, 688},
                     {395, 623, 681},
                     {412, 624, 675},
                     {436, 625, 668},
                     {465, 619, 665}},
                    {{164, 511, 601}, {200, 500, 606}, {306, 485, 611}, {386, 469, 621}, {434, 468, 630}}};
        case 2:
            return {895,
                    893,
                    895,
                    {},
                    {{170, 905, 910},
                     {181, 890, 921},
                     {206, 879, 928},
                     {241, 874, 931},
                     {284, 869, 935},
                     {330, 860, 948},
                     {369, 858, 956},
                     {377, 857, 956},
                     {389, 859, 939},
                     {395, 877, 907},
                     {408, 871, 904},
                     {438, 868, 903},
                     {465, 870, 901}},
                    {{168, 872, 926},
                     {191, 851, 933},
                     {212, 842, 934},
                     {268, 845, 940},
                     {325, 842, 953},
                     {379, 840, 964},
                     {437, 836, 974},
                     {443, 838, 905},
                     {471, 846, 911}}};
        case 3:
            return {1215,
                    1228,
                    1226,
                    {{166, 1140, 1181},
                     {187, 1120, 1194},
                     {216, 1117, 1194},
                     {250, 1113, 1191},
                     {292, 1100, 1189},
                     {350, 1091, 1190},
                     {383, 1092, 1187},
                     {391, 1092, 1170},
                     {396, 1095, 1145},
                     {411, 1105, 1144},
                     {438, 1110, 1143},
                     {464, 1110, 1148}},
                    {{165, 1255, 1289},
                     {206, 1268, 1308},
                     {245, 1267, 1315},
                     {296, 1276, 1327},
                     {339, 1288, 1338},
                     {382, 1296, 1336},
                     {413, 1300, 1316},
                     {437, 1303, 1314},
                     {450, 1287, 1310},
                     {460, 1281, 1300}},
                    {{163, 1180, 1253},
                     {214, 1176, 1268},
                     {263, 1165, 1268},
                     {349, 1153, 1289},
                     {433, 1140, 1304}}};
        default:
            return {1554,
                    1554,
                    1554,
                    {{166, 1432, 1495},
                     {191, 1420, 1500},
                     {237, 1407, 1500},
                     {275, 1405, 1496},
                     {327, 1402, 1485},
                     {390, 1402, 1473},
                     {396, 1411, 1461},
                     {433, 1420, 1462},
                     {460, 1425, 1469}},
                    {{166, 1612, 1690},
                     {191, 1608, 1697},
                     {237, 1608, 1707},
                     {275, 1611, 1709},
                     {327, 1622, 1709},
                     {390, 1636, 1709},
                     {397, 1645, 1700},
                     {433, 1646, 1687},
                     {460, 1642, 1682}},
                    {{165, 1496, 1610}, {231, 1493, 1614}, {275, 1490, 1618}, {398, 1468, 1640}}};
        }
    }
    switch (angle) {
    case 1:
        return {565,
                557,
                564,
                {{159, 485, 529},
                 {176, 480, 519},
                 {194, 475, 501},
                 {205, 473, 479},
                 {244, 463, 480},
                 {257, 458, 502},
                 {285, 452, 514},
                 {301, 448, 516},
                 {327, 444, 505},
                 {352, 442, 499},
                 {381, 440, 489},
                 {388, 440, 485},
                 {400, 440, 481},
                 {432, 440, 483},
                 {445, 448, 481},
                 {455, 449, 484},
                 {465, 450, 490},
                 {477, 456, 486}},
                {{155, 600, 655},
                 {181, 594, 665},
                 {200, 596, 667},
                 {225, 600, 667},
                 {240, 602, 670},
                 {264, 604, 670},
                 {299, 608, 670},
                 {328, 615, 675},
                 {381, 634, 681},
                 {406, 637, 685},
                 {432, 636, 685},
                 {452, 637, 683},
                 {483, 633, 682}},
                {{153, 548, 590},
                 {170, 527, 604},
                 {211, 515, 599},
                 {246, 512, 603},
                 {286, 520, 590},
                 {319, 517, 600},
                 {390, 498, 621},
                 {454, 491, 625},
                 {485, 495, 621}}};
    case 2:
        return {899,
                891,
                896,
                {},
                {{156, 908, 916},
                 {162, 899, 922},
                 {180, 887, 928},
                 {199, 887, 927},
                 {213, 889, 926},
                 {250, 893, 925},
                 {287, 896, 924},
                 {324, 891, 921},
                 {338, 892, 919},
                 {370, 891, 913},
                 {391, 890, 909},
                 {394, 885, 912},
                 {403, 885, 912},
                 {406, 888, 908},
                 {436, 879, 911},
                 {466, 879, 911},
                 {482, 893, 900}},
                {{156, 896, 923},
                 {181, 871, 933},
                 {211, 850, 932},
                 {247, 856, 928},
                 {285, 855, 922},
                 {303, 860, 921},
                 {327, 855, 926},
                 {380, 870, 929},
                 {442, 859, 924},
                 {454, 861, 920},
                 {490, 869, 916}}};
    case 3:
        return {1205,
                1201,
                1216,
                {{156, 1120, 1169},
                 {165, 1119, 1177},
                 {185, 1145, 1180},
                 {211, 1145, 1179},
                 {244, 1145, 1177},
                 {271, 1145, 1174},
                 {289, 1141, 1172},
                 {313, 1098, 1168},
                 {337, 1096, 1160},
                 {367, 1094, 1148},
                 {392, 1095, 1137},
                 {396, 1093, 1138},
                 {407, 1092, 1138},
                 {416, 1092, 1133},
                 {450, 1090, 1131},
                 {466, 1091, 1136},
                 {483, 1091, 1134}},
                {{161, 1245, 1294},
                 {190, 1259, 1297},
                 {224, 1253, 1298},
                 {261, 1240, 1303},
                 {289, 1241, 1303},
                 {315, 1244, 1303},
                 {330, 1248, 1303},
                 {365, 1265, 1303},
                 {395, 1270, 1303},
                 {413, 1269, 1302},
                 {452, 1270, 1296},
                 {458, 1264, 1296},
                 {466, 1262, 1294},
                 {477, 1261, 1293}},
                {{160, 1170, 1242},
                 {188, 1154, 1251},
                 {219, 1144, 1249},
                 {252, 1144, 1241},
                 {277, 1153, 1236},
                 {295, 1156, 1227},
                 {318, 1150, 1232},
                 {342, 1140, 1245},
                 {403, 1134, 1253},
                 {454, 1138, 1263},
                 {476, 1144, 1262}}};
    default:
        return {1537,
                1539,
                1539,
                {{160, 1451, 1481},
                 {177, 1443, 1480},
                 {215, 1430, 1486},
                 {243, 1421, 1489},
                 {288, 1416, 1484},
                 {312, 1414, 1480},
                 {332, 1413, 1474},
                 {393, 1407, 1449},
                 {449, 1409, 1451},
                 {485, 1412, 1456}},
                {{160, 1594, 1632},
                 {177, 1595, 1641},
                 {215, 1591, 1651},
                 {243, 1587, 1660},
                 {288, 1593, 1669},
                 {310, 1597, 1672},
                 {332, 1605, 1679},
                 {401, 1630, 1684},
                 {449, 1626, 1685},
                 {485, 1628, 1675}},
                {{159, 1485, 1592}, {197, 1482, 1592}, {232, 1487, 1590}, {264, 1490, 1587}}};
    }
}

struct Layers {
    QImage torso, left, right;
    explicit Layers(QSize dims) : torso(clearImage(dims)), left(clearImage(dims)), right(clearImage(dims)) {}
    void write(const QDir &out, QString type, int k) const {
        QString name = type + "_" + QString::number(k) + ".png";
        save(torso, out.filePath(name));
        save(left, out.filePath("armL_" + name));
        save(right, out.filePath("armR_" + name));
    }
};

Layers front(QString rigPath, QString type) {
    Rig rig(rigPath, type == "iris" ? "iris" : "cargo", type);
    Control c;
    c.idle = 0;
    Pose pose(rig.d, 0, c);
    Layers result(size);
    for (auto &layer : rig.layers) {
        if (layer.order < 3 || layer.order >= 60 || (type == "iris" && layer.order < 20 && layer.order > 3))
            continue;
        auto &m = layer.mesh;
        std::vector<Point> xy;
        for (Point p : m.uv)
            xy.push_back(pose.at(layer.binding, p) - Point{110, 6});
        bool l = layer.binding == Skin::ArmL || layer.binding == Skin::SleeveL;
        bool r = layer.binding == Skin::ArmR || layer.binding == Skin::SleeveR;
        m.paint(l ? result.left : r ? result.right : result.torso, m.texture, xy);
    }
    for (int y = 0; y < 177; ++y)
        std::fill_n(reinterpret_cast<QRgb *>(result.torso.scanLine(y)), size.width(), 0);
    return result;
}

QRgb matte(const QImage &im, QRgb c, bool iris, int x, int y) {
    int r = qRed(c), g = qGreen(c), b = qBlue(c);
    if (iris && y > 758) {
        if (g > 80)
            return 0;
        if (g > 56)
            return qPremultiply(qRgba(28, 14, 36, qRound(255 * smooth(80, 56, g))));
    }
    int d = std::max({std::abs(r - 156), std::abs(g - (iris ? 139 : 145)), std::abs(b - (iris ? 172 : 184))});
    if (d < 18 && r - g < (iris ? 26 : 20))
        return 0;
    if (d < 80 && r < 185 && r - g < (iris ? 30 : 24) && b - g < 49) {
        bool edge = false;
        for (int i = -2; i <= 2 && !edge; ++i)
            for (int j = -2; j <= 2 && !edge; ++j) {
                auto z = im.pixel(x + i, y + j);
                edge = std::abs(qRed(z) - 156) < 10 && std::abs(qGreen(z) - (iris ? 139 : 145)) < 10 &&
                       std::abs(qBlue(z) - (iris ? 172 : 184)) < 12;
            }
        if (edge) {
            if (d < 27)
                return 0;
            return qPremultiply(qRgba(33, 17, 43, qRound(255 * smooth(20, 84, d))));
        }
    }
    if (r - b > 17 && g > 86) {
        double t = smooth(114, 231, r) * smooth(15, 54, r - b);
        return qRgb(std::min(255, r + qRound(3 * t)), std::min(255, g + qRound((iris ? 10 : 15) * t)),
                    std::min(255, b + qRound((iris ? 10 : 15) * t)));
    }
    return c;
}

void recover(QImage &torso, int y, Span fill, Span strip) {
    int l = qRound(std::max(fill.left, strip.left)), r = qRound(std::min(fill.right, strip.right));
    if (r - l < 4)
        return;
    auto pixel = [&](int x) { return torso.pixel(x, y); };
    bool prev = qAlpha(pixel(l - 2)), next = qAlpha(pixel(r + 1));
    if (!prev && !next)
        return;
    auto a = pixel(prev ? l - 3 : r + 2), b = pixel(next ? r + 2 : l - 3);
    if (!qAlpha(a))
        a = b;
    if (!qAlpha(b))
        b = a;
    for (int x = l; x < r; ++x)
        torso.setPixel(x, y, interpolate(a, b, qRound(256 * smooth(l, r, x + .5))));
}

Layers separate(const QImage &source, const View &v, int angle, bool iris) {
    Layers result(sheet);
    auto &body = result.torso;
    for (int y = 121; y < (iris ? 803 : 830); ++y) {
        auto a = limits(v.left, y + .5), b = limits(v.right, y + .5), fill = limits(v.fill, y + .5);
        if (angle == 2 && !iris && y >= 432) {
            static const Strip fingers{{432, 880, 911},   {439, 879, 911},   {455, 878.5, 911},
                                       {456, 881, 911},   {466, 882.4, 911}, {469, 883, 909},
                                       {470, 883, 905},   {474, 884.5, 905}, {477, 887, 898.6},
                                       {478, 892, 898.6}, {481.5, 894, 898}};
            b = limits(fingers, y + .5);
        }
        for (int x = int(v.waist) - 157; x < int(v.waist) + 157; ++x) {
            QRgb c = source.pixel(x, y);
            if (y < 155) {
                // На верхнем срезе шеи продолжаем тень под подбородком,
                // исключая из текстуры кончики волос.
                double dx = std::abs(x + .5 - v.neck);
                int cut = angle > 2 ? 146 : (angle == 2 ? 144 : 142);
                if (y < cut) {
                    if (dx > 15.8)
                        continue;
                    double u = smooth(121, cut, y);
                    c = interpolate(qRgb(192, 112, 99), qRgb(255, 191, 169), qRound(u * 256));
                    if (dx > 15)
                        c = qRgb(92, 50, 53);
                } else if (dx > 16 + (y - cut) * 1.2 || (dx > 15 && qRed(c) - qBlue(c) < 12 && y < 150))
                    continue;
            }
            c = matte(source, c, iris, x, y);
            if (!qAlpha(c))
                continue;
            QImage &dst = a.contains(x + .5) ? result.left : b.contains(x + .5) ? result.right : body;
            dst.setPixel(x, y, c);
        }
        if (!iris && y > 320 && y < 460) {
            // Контраст нитей на сиреневой ткани близок к матту листа.
            // Внутренние блики восстанавливаются непосредственно по оригиналу.
            for (int x = int(v.waist) - 83; x < int(v.waist) + 83; x++) {
                if (qAlpha(body.pixel(x, y)) == 255 || a.contains(x + .5) || b.contains(x + .5))
                    continue;
                if (qAlpha(body.pixel(x - 5, y)) && qAlpha(body.pixel(x + 5, y)) &&
                    qAlpha(body.pixel(x, y - 1))) {
                    auto c = source.pixel(x, y);
                    if (qRed(c) - qGreen(c) > 13 || qGreen(c) < 131)
                        body.setPixel(x, y, c);
                }
            }
        }
        if (angle == 2 && !iris && y > 215 && y < 325 && fill.right > b.left) {
            QRgb sample = body.pixel(qRound(b.left) - 4, y);
            if (qAlpha(sample) && y > 220)
                for (int x = qRound(b.left) - 1; x < fill.right; x++)
                    body.setPixel(x, y, sample);
        }
        if (angle != 4 || iris) {
            recover(body, y, fill, a);
            recover(body, y, fill, b);
        }
        if (angle == 2 && !iris && y >= 327 && y < 484) {
            // Восстановление кармана и отворота за ладонью.
            const int lo = y < 389 ? 885 : 874, hi = y < 390 ? 919 : 914;
            for (int x = lo; x < hi; ++x) {
                QRgb a = body.pixel(lo - 1, y), z = body.pixel(hi + 1, y);
                double t = smooth(lo, hi, x);
                body.setPixel(x, y, interpolate(a, z, qRound(256 * t)));
            }
        }
        if (angle == 2 && iris && y >= 407 && y < 467) {
            for (int x = 864; x <= 904; ++x) {
                QRgb a = body.pixel(861, y), z = body.pixel(909, y);
                body.setPixel(x, y, interpolate(a, z, qRound(256 * smooth(864, 904, x))));
            }
        }
        if (!iris && y >= 324 && y <= 456) {
            // Подол и планки, замкнутые внутри непрозрачного контура шорт.
            for (int x = int(v.waist) - 78; x < int(v.waist) + 78; x++) {
                if (qAlpha(body.pixel(x, y)) >= 230 || a.contains(x + .5) || b.contains(x + .5))
                    continue;
                auto c = source.pixel(x, y);
                if (qAlpha(body.pixel(x, y - 1)) > 150 && qAlpha(body.pixel(x - 7, y)) > 150 &&
                    qAlpha(body.pixel(x + 7, y)) > 150 && std::abs(x - v.waist) > 5)
                    body.setPixel(x, y, c);
            }
        }
        if (!iris && (angle == 1 || angle == 3) && y >= 323 && y < 458) {
            // Контур бокового шва шорт за дальней рукой.
            static const Strip shorts{{323, 509, 1244}, {334, 504, 1251}, {342, 502, 1254}, {380, 489, 1269},
                                      {384, 485, 1270}, {400, 481, 1270}, {403, 485, 1269}, {431, 483, 1270},
                                      {437, 486, 1268}, {449, 486, 1269}, {454, 486, 1268}, {458, 492, 1261}};
            auto edge = limits(shorts, y + .5);
            int dir = angle == 1 ? 1 : -1;
            int ix = qRound(angle == 1 ? edge.left : edge.right);
            auto c = body.pixel(ix + dir * 5, y);
            if (qAlpha(c))
                for (int dx = 0; dx <= 4; ++dx) {
                    int x = ix + dx * dir;
                    if (qAlpha(body.pixel(x, y)) < 200)
                        body.setPixel(x, y, dx ? c : qRgb(42, 21, 57));
                }
        }
        if (!iris && angle == 2 && y >= 199 && y < 392) {
            // У локтя линия с листа должна двигаться с рукой.
            for (int dir : {-1, 1}) {
                int x = qRound(dir < 0 ? b.left : b.right - 1);
                if (qAlpha(result.right.pixel(x, y)) > 0)
                    result.right.setPixel(x, y, qRgb(69, 38, 45));
                int donor = x + dir * 4;
                QRgb c = body.pixel(donor, y);
                if (qAlpha(c))
                    for (int dx = -2; dx <= 3; ++dx)
                        body.setPixel(x + dx * dir, y, c);
            }
        }
        if (!iris && angle == 2 && y >= 206 && y <= 330) {
            static const Strip contour{{206, 0, 935}, {212, 0, 934}, {233, 0, 929}, {260, 0, 925},
                                       {285, 0, 923}, {307, 0, 922}, {323, 0, 925}, {331, 0, 929}};
            int edge = qRound(limits(contour, y).right);
            QRgb c = body.pixel(881, y);
            if (y < 271)
                c = qRgb(81, 50, 94);
            for (int x = 911; x < 940; ++x) {
                if (y < 264 && x >= 926)
                    body.setPixel(x, y, matte(source, source.pixel(x, y), false, x, y));
                else if (x >= edge)
                    body.setPixel(x, y, 0);
                else
                    body.setPixel(x, y, x + 1 == edge ? qRgb(56, 28, 63) : c);
            }
        }
        // Небольшой нахлёст по швам предотвращает разрыв при билинейной фильтрации.
        if (y < 234 || (iris && y < 378))
            for (auto edge : {a.left, a.right, b.left, b.right}) {
                int ix = qRound(edge);
                if (ix < 3)
                    continue;
                bool lo = qAlpha(body.pixel(ix - 2, y)), hi = qAlpha(body.pixel(ix + 2, y));
                if (!lo && !hi)
                    continue;
                for (int i = -1; i <= 1; ++i) {
                    if (!qAlpha(body.pixel(ix + i, y))) {
                        auto c = matte(source, source.pixel(ix + i, y), iris, ix + i, y);
                        if (qAlpha(c))
                            body.setPixel(ix + i, y, c);
                    }
                }
            }
    }
    return result;
}

void clean(QImage &image) {
    // Отбрасываем единичные пиксели шума и отсечённые штрихи.
    std::vector<bool> seen(image.width() * image.height());
    for (int y = 1; y < image.height() - 1; ++y)
        for (int x = 1; x < image.width() - 1; ++x) {
            const int k = x + y * image.width();
            if (seen[k] || !qAlpha(image.pixel(x, y)))
                continue;
            std::vector<QPoint> points{{x, y}};
            seen[k] = true;
            for (size_t i = 0; i < points.size(); ++i) {
                auto p = points[i];
                for (QPoint d : {QPoint(-1, 0), QPoint(1, 0), QPoint(0, -1), QPoint(0, 1)}) {
                    auto q = p + d;
                    int j = q.x() + q.y() * image.width();
                    if (image.valid(q) && !seen[j] && qAlpha(image.pixel(q))) {
                        seen[j] = true;
                        points.push_back(q);
                    }
                }
            }
            if (points.size() < 50)
                for (auto p : points)
                    image.setPixel(p, 0);
        }
}

double mapY(double y, bool iris, bool arm) {
    static const Strip haori{{170, 115, 115}, {205, 151, 151}, {223, 165, 165}, {297, 223, 223},
                             {339, 252, 252}, {410, 308, 308}, {562, 425, 431}, {583, 441, 447},
                             {634, 480, 487}, {714, 545, 545}, {831, 642, 642}, {1036, 800, 800},
                             {1044, 806, 806}};
    static const Strip cargo{{170, 119, 119}, {192, 135, 135}, {222, 159, 159}, {286, 210, 210},
                             {385, 293, 299}, {435, 328, 343}, {495, 373, 398}, {585, 444, 475},
                             {602, 457, 492}, {714, 550, 550}, {925, 728, 728}, {1036, 824, 824},
                             {1044, 831, 831}};
    auto values = limits(iris ? haori : cargo, y);
    return arm ? values.right : values.left;
}

// В правых видах асимметричные мотивы не должны переходить на другую
// сторону. Поясные детали переносим с сохранением положения на ткани.
void buckle(QImage &body) {
    auto original = body;
    const Strip strip{{330, 515, 524}, {335, 515, 525}, {344, 513, 523}, {348, 508, 525},
                      {354, 504, 529}, {360, 504, 529}, {366, 507, 525}, {372, 507, 522},
                      {393, 504, 518}, {417, 501, 516}, {450, 501, 517}, {471, 502, 517}};
    for (int y = 330; y < 471; ++y) {
        auto band = limits(strip, y + .5);
        int l = qRound(band.left), r = qRound(band.right);
        int lo = std::max(l - 1, y < 350 ? 506 : 500), hi = r + 2;
        for (int x = lo; x < hi; ++x) {
            QRgb a = original.pixel(lo - 1, y), b = original.pixel(hi + 1, y);
            if (y < 350 && x > 510)
                a = b;
            if (y > 451)
                a = b = original.pixel(523, y);
            if (y == 330)
                a = b = original.pixel(527, 330);
            body.setPixel(x, y, interpolate(a, b, qRound(256 * smooth(lo, hi, x))));
        }
        for (int x = l; x < r; ++x)
            body.setPixel(1078 - x, y, original.pixel(x, y));
    }
    for (int y = 462; y < 474; ++y)
        for (int x = 500; x < 519; ++x)
            body.setPixel(x, y, original.pixel(523, y));
}

void obi(QImage &body, const QImage &ref) {
    const Strip sides{{252, 503, 560}, {304, 499, 561}, {368, 490, 566},
                      {425, 484, 569}, {444, 484, 571}, {481, 483, 574}};
    auto src = body;
    for (int y = 252; y < 480; ++y) {
        auto s = limits(sides, y + .5);
        int start = qRound(s.left), end = qRound(s.right);
        for (int x = 500; x < 581; ++x) {
            // Дальняя пола, подол и верх бёдер за исходным узлом и хвостами.
            if (y >= 422 && x >= 535 && x <= 569) {
                auto under = src.pixel(x < 554 ? 536 : 569, y);
                if (y <= 426)
                    under = src.pixel(521, y);
                if (y >= 427 && x >= 542 && x <= 565) {
                    auto donor = src.pixel(x, 483);
                    double blend = smooth(14, 3, std::abs(x - 553)) * smooth(429, 480, y);
                    if (qAlpha(donor) < 180 && y < 466)
                        donor = qRgb(217, 147, 126);
                    under = interpolate(under, donor, qRound(256 * blend));
                }
                body.setPixel(x, y, under);
            }
            if (y <= 441 && x >= end - 1 && x < 578)
                body.setPixel(x, y, src.pixel(584, y));
        }
        for (int x = start - 12; x <= end; ++x) {
            double u = (x + .5 - s.left) / (s.right - s.left);
            double sx = 268 - 85 * u;
            const bool tail = y > 316 && y < 422 && sx < (y < 401 ? 256 + (y - 300) * .28 : 685 - y);
            if (y >= 422) {
                double near = 252. + (480 - y) * .048,
                       far = y < 460 ? 274.4 - (460 - y) * .045 : 274.4 - (y - 460) * 1.13;
                if (sx < near || sx > far)
                    continue;
            } else if (x < start && !tail)
                continue;
            auto c = sample(ref, sx - .5, y);
            if (qRed(c) > qBlue(c) + 25)
                c = matte(ref, c, true, int(sx), y);
            body.setPixel(x, y, c);
        }
    }
}

void bodice(QImage &body, const QImage &ref) {
    const Strip dest{{153, 543, 581}, {158, 530, 588}, {171, 521, 595}, {189, 506, 596},
                     {205, 494, 597}, {216, 490, 598}, {225, 490, 600}, {241, 494, 602},
                     {254, 501, 599}, {283, 514, 589}, {294, 516, 589}};
    const Strip front{{153, 205, 246}, {158, 191, 259}, {171, 183, 271}, {189, 180, 279},
                      {205, 174, 282}, {216, 171, 283}, {225, 171, 283}, {241, 175, 280},
                      {254, 181, 274}, {283, 191, 267}, {294, 191, 267}};
    for (int y = 153; y < 294; y++) {
        auto t = limits(dest, y + .5), s = limits(front, y + .5);
        for (int x = qRound(t.left); x < qRound(t.right); x++) {
            auto old = body.pixel(x, y);
            if (qAlpha(old) < 128)
                continue;
            double u = (x + .5 - t.left) / (t.right - t.left);
            double sk = std::lerp(.055, .173, smooth(152, 195, y)) * smooth(296, 259, y);
            double sx = std::lerp(s.right, s.left, u + sk * 4 * u * (1 - u));
            auto c = sample(ref, sx - .5, y);
            c = matte(ref, c, false, int(sx), y);
            if (!qAlpha(c))
                continue;
            body.setPixel(x, y, interpolate(old, c, qRound(256 * smooth(152, 157, y) * smooth(294, 290, y))));
        }
    }
}

void back(QImage &body) {
    auto src = body;
    for (int y = 158; y < 241; y++) {
        const double t = (y - 158) / 82.;
        double band = 1244. - 32 * t * t;
        for (int x = 1168; x < 1254; x++) {
            auto c = src.pixel(x, y);
            if (qAlpha(c) < 170)
                continue;
            if (std::abs(band - x) < 12 && y >= 158 && (qRed(c) > 58 || y > 162)) {
                auto donor = src.pixel(1198, y);
                if (qRed(donor) > qBlue(donor) + 20)
                    body.setPixel(x, y, donor);
            }
            const int sx = 2417 - x;
            auto stripe = src.pixel(sx, y);
            if (std::abs(sx - band) < 10 && qAlpha(stripe) > 175)
                body.setPixel(x, y, stripe);
        }
    }
}

void wrist(Layers &dst, int angle) {
    auto &arm = dst.left;
    QImage original = arm;
    int y0 = angle == 3 ? 497 : 495;
    auto edges = [](const QImage &im, int y) {
        int l = 0, r = im.width() - 1;
        while (l < r && qAlpha(im.pixel(l, y)) < 63)
            ++l;
        while (r > l && qAlpha(im.pixel(r, y)) < 63)
            --r;
        return Span{double(l), double(r + 1)};
    };
    auto a = edges(arm, y0 - 16), b = edges(arm, y0 + 14);
    for (int y = y0 - 15; y < y0 + 14; ++y) {
        double t = (y - y0 + 16) / 30.;
        auto L = std::lerp(a.left, b.left, t), R = std::lerp(a.right, b.right, t);
        for (int x = 0; x < arm.width(); ++x) {
            double u = (x + .5 - L) / (R - L);
            if (u < 0 || u > 1) {
                arm.setPixel(x, y, 0);
                continue;
            }
            auto s = sample(original, std::lerp(a.left, a.right, u) - .5, y0 - 16);
            auto d = sample(original, std::lerp(b.left, b.right, u) - .5, y0 + 14);
            arm.setPixel(x, y, interpolate(s, d, qRound(t * 256)));
        }
    }
    if (angle != 2) {
        auto band = edges(dst.right, y0);
        if (band.right - band.left < 3)
            return;
        auto from = edges(original, y0);
        const double move = (band.left + band.right - from.left - from.right) * .5;
        for (int y = y0 - 11; y <= y0 + 11; y++)
            for (int x = qRound(from.left) - 5; x <= qRound(from.right) + 5; x++) {
                auto c = original.pixel(x, y);
                int tx = qRound(x + move);
                if (tx < band.left - 2 || tx > band.right + 1)
                    continue;
                if (qAlpha(c) > 64 && qBlue(c) > qRed(c) + 8 && dst.right.valid(tx, y) &&
                    std::abs(y - y0) <= 7)
                    dst.right.setPixel(tx, y, c);
            }
    }
}

// Угол камеры скрывает часть плеча за грудью, но для интерполяции
// следующего угла в этих сечениях нужна непрерывная поверхность.
void support(Layers &layers, const View &v, int angle, bool iris) {
    if (!iris && (angle == 1 || angle == 3)) {
        auto &arm = angle == 1 ? layers.left : layers.right;
        const Strip fore{{164, 515, 525}, {181, 506, 530}, {197, 504, 529}, {246, 503, 529}, {278, 503, 524},
                         {309, 501, 519}, {335, 489, 511}, {361, 483, 501}, {395, 476, 491}, {444, 473, 488}};
        const Strip aft{{166, 1243, 1250}, {184, 1232, 1257}, {210, 1230, 1262}, {289, 1237, 1260},
                        {320, 1243, 1265}, {362, 1249, 1272}, {390, 1255, 1273}, {450, 1254, 1274}};
        for (int y = 162; y < (angle == 1 ? 278 : 222); ++y) {
            auto bounds = limits(angle == 1 ? fore : aft, y + .5);
            for (int x = qRound(bounds.left); x < qRound(bounds.right); ++x) {
                if (qAlpha(layers.torso.pixel(x, y)) < 252 || qAlpha(arm.pixel(x, y)))
                    continue;
                double u = (x + .5 - bounds.left) / (bounds.right - bounds.left);
                double t = 4 * u * (1 - u);
                arm.setPixel(x, y, interpolate(qRgb(225, 150, 137), qRgb(255, 207, 187), qRound(t * 256)));
            }
        }
    }
    if (!iris) {
        auto &body = layers.torso;
        for (int y = 338; y < 453; ++y)
            for (int x = int(v.waist) - 77; x < int(v.waist) + 77; ++x) {
                if (qAlpha(body.pixel(x, y)) > 240 || std::abs(x - v.waist) < 5)
                    continue;
                if (qAlpha(body.pixel(x, y - 2)) == 255 && qAlpha(body.pixel(x, y + 2)) == 255)
                    body.setPixel(x, y, interpolate(body.pixel(x, y - 2), body.pixel(x, y + 2), 128));
            }
    }
    if (angle == 4)
        return;
    // Гармоническое продолжение теней внутри непросматриваемых участков.
    // Контуры с исходного листа остаются граничными условиями.
    auto &im = layers.torso;
    std::vector<QPoint> hidden;
    for (int y = 170; y < (iris ? 407 : 323); ++y) {
        auto a = limits(v.left, y + .5), b = limits(v.right, y + .5), fill = limits(v.fill, y + .5);
        for (int x = qRound(fill.left); x < qRound(fill.right); ++x) {
            if ((a.contains(x + .5) || b.contains(x + .5)) && qAlpha(im.pixel(x, y)) == 255)
                hidden.push_back({x, y});
        }
    }
    for (int pass = 0; pass < 48; pass++)
        for (auto p : hidden) {
            auto center = im.pixel(p);
            auto neighbor = [&](int x, int y) {
                auto c = im.pixel(p + QPoint(x, y));
                return qAlpha(c) == 255 ? c : center;
            };
            auto a = interpolate(neighbor(-1, 0), neighbor(1, 0), 128);
            auto b = interpolate(neighbor(0, -1), neighbor(0, 1), 128);
            im.setPixel(p, interpolate(a, b, 128));
        }
}

Layers project(const Layers &src, const View &view, int angle, bool iris, bool flip) {
    Layers dst(size);
    for (int layer = 0; layer < 3; ++layer) {
        bool arm = layer != 0;
        const QImage &source = arm ? (layer == 1 ? src.left : src.right) : src.torso;
        bool left = (angle > 2) != (!flip == (layer == 1));
        QImage &out = arm ? (left ? dst.left : dst.right) : dst.torso;
        for (int y = 177; y < 1044; ++y) {
            if (arm && y > 636)
                break;
            const double sy = mapY(y + .5, iris, arm);
            const double center = std::lerp(std::lerp(view.neck, view.waist, smooth(157, 264, sy)),
                                            view.ankle, smooth(380, 691, sy));
            double scale = iris ? 1.29 : 1.25;
            if (!iris)
                scale += .05 * smooth(341, 207, y);
            if (!iris && angle == 4)
                scale += .015;

            for (int x = 0; x < size.width(); ++x) {
                double sx = center + (x + .5 - 210) * (flip ? -1. : 1.) / scale;
                QRgb c = sample(source, sx - .5, sy - .5);
                if (qAlpha(c))
                    out.setPixel(x, y, c);
            }
        }
    }
    clean(dst.torso);
    clean(dst.left);
    clean(dst.right);
    if (angle == 2) {
        if (iris) {
            // На исходном листе под пальцами сразу видна нога.
            auto &hand = flip ? dst.left : dst.right;
            for (int y = 566; y < 615; y++)
                for (int x = 160; x < 260; x++) {
                    double u = flip ? x : 419 - x;
                    double end = std::min({602., 590. + .72 * (u - 199), 586. + .91 * (241 - u)});
                    auto c = hand.pixel(x, y);
                    if (y > end || u < 198 || u > 241)
                        hand.setPixel(x, y, 0);
                    else if (y > end - 1.4)
                        hand.setPixel(x, y, qRgb(120, 66, 65));
                    else if (y > 576 && (qRed(c) < 155 || qRed(c) < qBlue(c) + 6) && qAlpha(c) > 170 &&
                             u > 202 && u < 239)
                        hand.setPixel(x, y, qRgb(164, 97, 83));
                }
        }
        // Профиль полностью закрывает дальнюю руку.
        if (flip)
            dst.right = dst.left;
        else
            dst.left = dst.right;
    }
    return dst;
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3)
        return 1;
    QDir ref(argv[1]), out(argv[2]);
    if (!out.mkpath("."))
        return 2;
    QDir rig(out.absoluteFilePath("../.."));
    if (!rig.exists("skeleton.json"))
        rig = QDir(ref.absoluteFilePath(".."));
    try {
        for (QString type : {"top", "tank", "iris"}) {
            QImage source(ref.filePath((type == "top" ? "cargo-final" : type) + ".png"));
            if (source.size() != sheet)
                return 3;
            bool iris = type == "iris";
            front(rig.absolutePath(), type).write(out, type, 0);
            for (int angle = 1; angle <= 4; ++angle) {
                View v = seams(angle, iris);
                auto layers = separate(source, v, angle, iris);
                support(layers, v, angle, iris);
                if (!iris && angle == 2) {
                    for (int y = 185; y < 264; ++y)
                        for (int x = 926; x < 938; ++x)
                            layers.torso.setPixel(x, y, matte(source, source.pixel(x, y), false, x, y));
                }
                project(layers, v, angle, iris, false).write(out, type, 8 - angle);
                if (angle == 4)
                    continue;
                if (angle == 1) {
                    if (iris)
                        obi(layers.torso, source);
                    else {
                        buckle(layers.torso);
                        if (type == "top")
                            bodice(layers.torso, source);
                    }
                }
                if (angle == 3 && type == "top")
                    back(layers.torso);
                if (angle == 2 && type == "top") {
                    QImage tank(ref.filePath("tank.png"));
                    if (tank.size() != sheet)
                        return 3;
                    auto other = separate(tank, v, 2, false);
                    support(other, v, 2, false);
                    for (int y = 152; y < 264; ++y)
                        for (int x = 853; x < 938; ++x) {
                            auto c = x >= 926 ? matte(tank, tank.pixel(x, y), false, x, y)
                                              : other.torso.pixel(x, y);
                            layers.torso.setPixel(
                                x, y,
                                interpolate(
                                    layers.torso.pixel(x, y), c,
                                    qRound(256 *
                                           (x >= 926 ? 1 : smooth(233, 206, y) * smooth(853, 874, x)))));
                            layers.right.setPixel(x, y, other.right.pixel(x, y));
                        }
                }
                auto reverse = project(layers, v, angle, iris, true);
                if (!iris)
                    wrist(reverse, angle);
                reverse.write(out, type, angle);
            }
        }
    } catch (const std::exception &e) {
        std::cerr << e.what() << '\n';
        return 4;
    }
}
