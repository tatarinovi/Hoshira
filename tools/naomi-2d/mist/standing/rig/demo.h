#pragma once
#include "interaction.h"
#include <numbers>

inline double wearing(double time) {
    return std::clamp((std::min(time,Rig::seconds-time)-.45)/3.2,0.,1.);
}

// Такой же ввод, как от мыши в окне. Обратный ход после 4,6 с
// полностью определяется временем затухания в Interaction.
inline void stroke(Interaction &touch, double time) {
    double s=time-.8;
    double angle=2*std::numbers::pi*1.1*s;
    if (s>=0 && s<3.8) touch.move({94.*std::sin(angle),15.*std::cos(angle)});
    else touch.leave();
    touch.update(1./Rig::fps);
}
