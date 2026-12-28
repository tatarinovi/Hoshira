// Split the rear Street bob. All pivots use the original 320 x 270 canvas.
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

// Paths overlap under the denser locks. The tips can travel without opening
// seams and the two diamond clips are only present on the crown.
QImage part(const QImage &bob, QPainterPath mask) {
    QImage image(bob.size(), QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter p(&image);
    p.setRenderHint(QPainter::Antialiasing);
    p.setClipPath(mask);
    p.drawImage(0, 0, bob);
    return image;
}

// A tapered pair of curves follows the ink line towards each loose tip.
void strand(QImage &image, const char *tint, QPointF start, QPointF a, QPointF b,
            QPointF tip, QPointF c, QPointF d) {
    QPainterPath path(start);
    path.cubicTo(a, b, tip);
    path.cubicTo(c, d, start);
    QPainter p(&image);
    p.setRenderHint(QPainter::Antialiasing);
    p.fillPath(path, QColor(tint));
}

void save(const QImage &image, const QString &name, QRect crop) {
    if (!image.copy(crop).save(name + ".png")) qFatal("Cannot save %s", qPrintable(name));
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 3) qFatal("Usage: hair-bake bob.png output-directory");
    const QImage bob(argv[1]);
    if (bob.size() != QSize(320, 270) || !QDir::setCurrent(argv[2]))
        qFatal("Expected the Street bob and an output directory");

    auto crown = part(bob, shape({{0, 0}, {320, 0}, {320, 128}, {277, 128}, {274, 158},
                                  {263, 195}, {238, 234}, {226, 247}, {203, 247}, {203, 239},
                                  {134, 244}, {120, 246}, {115, 246}, {111, 251}, {78, 229}, {68, 203},
                                  {62, 159}, {58, 112}, {69, 74}, {0, 60}}));
    strand(crown, "#99664362", {78, 95}, {91, 60}, {119, 31}, {147, 37}, {121, 34}, {90, 69});
    strand(crown, "#88452946", {176, 29}, {201, 16}, {243, 53}, {250, 91}, {238, 50}, {201, 19});
    strand(crown, "#8a9b6189", {100, 43}, {113, 28}, {137, 16}, {150, 17}, {132, 19}, {117, 30});
    // The source stopped at the old collar. Finish the tapered nape where
    // the neck and the headphones can now move independently.
    strand(crown, "#18101e", {124, 227}, {135, 248}, {145, 249}, {152, 252}, {141, 241}, {146, 224});
    strand(crown, "#392438", {131, 235}, {137, 244}, {144, 248}, {151, 251}, {144, 246}, {142, 245});
    strand(crown, "#170f1c", {199, 220}, {199, 239}, {194, 243}, {189, 251}, {200, 248}, {210, 240});
    strand(crown, "#28172a", {218, 221}, {211, 237}, {202, 245}, {196, 253}, {212, 249}, {220, 233});
    strand(crown, "#5d3b5a", {223, 221}, {214, 238}, {204, 248}, {199, 251}, {215, 247}, {224, 232});

    auto farLeft = part(bob, shape({{0, 55}, {86, 55}, {71, 99}, {58, 135},
                                    {35, 165}, {25, 181}, {24, 215}, {36, 233}, {0, 237}}));
    strand(farLeft, "#26172b", {43, 132}, {25, 156}, {-14, 190}, {24, 219}, {-10, 188}, {28, 157});
    strand(farLeft, "#bc99618a", {48, 132}, {32, 154}, {16, 175}, {18, 204}, {18, 177}, {36, 151});
    strand(farLeft, "#381f37", {29, 113}, {13, 140}, {17, 151}, {23, 162}, {19, 149}, {16, 141});
    strand(farLeft, "#322035", {17, 199}, {16, 219}, {26, 229}, {44, 232}, {29, 228}, {17, 217});

    auto left = part(bob, shape({{31, 204}, {43, 170}, {54, 133}, {58, 120}, {77, 98}, {84, 105},
                                 {82, 185}, {98, 246}, {98, 266}, {28, 257}}));
    strand(left, "#29182d", {76, 104}, {56, 129}, {32, 156}, {31, 205}, {30, 159}, {48, 134});
    strand(left, "#51334f", {72, 110}, {48, 138}, {40, 153}, {34, 177}, {43, 154}, {51, 140});
    strand(left, "#28172e", {53, 176}, {24, 218}, {37, 254}, {65, 257}, {39, 251}, {29, 221});
    strand(left, "#84614467", {52, 151}, {35, 197}, {31, 219}, {46, 238}, {33, 213}, {38, 200});
    strand(left, "#b886507a", {64, 178}, {59, 214}, {66, 240}, {86, 254}, {70, 237}, {64, 215});
    strand(left, "#bb2b192f", {71, 208}, {76, 240}, {80, 251}, {97, 257}, {85, 251}, {77, 236});

    auto farRight = part(bob, shape({{268, 115}, {320, 128}, {320, 253}, {265, 251},
                                     {273, 225}, {277, 190}, {267, 154}, {270, 142}}));
    strand(farRight, "#2b192f", {275, 134}, {299, 159}, {324, 206}, {284, 230}, {321, 205}, {295, 157});
    strand(farRight, "#7c865577", {284, 155}, {301, 186}, {295, 206}, {292, 216}, {298, 196}, {294, 178});

    auto right = part(bob, shape({{259, 155}, {268, 144}, {278, 158}, {285, 189},
                                  {282, 236}, {272, 264}, {250, 261}, {244, 253},
                                  {231, 249}, {221, 229}, {243, 202}}));
    strand(right, "#251327", {278, 185}, {286, 216}, {277, 244}, {255, 258}, {277, 240}, {283, 215});
    strand(right, "#b46d4564", {270, 172}, {277, 205}, {262, 235}, {252, 246}, {264, 229}, {272, 202});
    strand(right, "#9c8e5874", {258, 209}, {253, 229}, {246, 244}, {234, 249}, {244, 241}, {250, 232});

    save(crown, "crown", {0, 0, 320, 270});
    save(farLeft, "left-outer", {0, 50, 90, 200});
    save(left, "left-inner", {20, 90, 85, 180});
    save(farRight, "right-outer", {255, 90, 65, 175});
    save(right, "right-inner", {215, 140, 76, 130});
}
