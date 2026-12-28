#pragma once

#include "mesh.h"

namespace mist {
// В просветах между прядями после отделения светло-серой подложки
// остались почти нейтральные пиксели. Ослабляем альфу локально.
// Тёмные линии, тёплые блики и сам синий бант сохраняем.
inline void refineEdges(QImage &layer, int layerIndex) {
    if (layerIndex!=0 && layerIndex!=29) return;
    if (layer.format()!=QImage::Format_ARGB32 || layer.size()!=QSize(1024,1920))
        throw std::runtime_error("Ожидается слой Standing с прямой альфой");
    auto removeGray=[&](QRect r) {
        for (int y=r.top();y<=r.bottom();++y) {
            auto row=reinterpret_cast<QRgb *>(layer.scanLine(y));
            for (int x=r.left();x<=r.right();++x) {
                QRgb c=row[x];
                int alpha=qAlpha(c), warm=qRed(c)-qBlue(c);
                if (!alpha || warm>=24 || qGreen(c)<=100) continue;
                double matte=smooth(100,146,qGreen(c))*smooth(24,9,warm);
                int a=qRound(alpha*(1-matte));
                row[x]=a ? qRgba(qRed(c),qGreen(c),qBlue(c),a) : 0;
            }
        }
    };
    if (layerIndex==0) {
        removeGray({387,185,18,24});
        removeGray({381,241,16,28});
        removeGray({389,280,16,31});
        removeGray({434,344,10,14});
        removeGray({444,353,4,5});
        removeGray({460,351,14,17});
    } else {
        // Просвет за правой петлёй банта принадлежит маске косы.
        removeGray({635,380,12,22});
        removeGray({624,579,8,6});
        removeGray({620,593,9,16});
        // Отдельная пара точек с ореолом на руке, за концом косы.
        for (int y=586;y<=604;++y)
            for (int x=630;x<=638;++x) layer.setPixel(x,y,0);
    }
}
}
