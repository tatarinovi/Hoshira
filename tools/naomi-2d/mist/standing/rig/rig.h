#pragma once

#include <QImage>
#include <QString>
#include <memory>

struct Controls {
    double breath=1, weight=1, arms=1, head=1, blink=1, hair=1, braid=1, skirt=1;
    double reaction=0, lean=0, follow=0;
    double headphones=0;
};

class Rig {
public:
    static constexpr int width=1024, height=1920, fps=30, seconds=9;
    explicit Rig(const QString &source);
    QImage draw(double seconds, const Controls &controls, bool wire=false) const;
    QPointF crown(double seconds, const Controls &controls) const;
    void check(const QString &out, bool animate) const;

private:
    struct Data;
    std::shared_ptr<const Data> data;
};

int showViewer(int argc, char **argv, Rig &rig);
