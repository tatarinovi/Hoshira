// Обратное смещение в координатах исходного холста 640 × 1080.
// Положительное смещение выборки по Y поднимает деталь на экране.
vec2 expressionUV(vec2 p, int layer, vec4 mood) {
    if (layer == 2) {
        // Границы век и уголки глаз остаются на месте. При закрытии
        // век вызывающий код ослабляет взгляд до нуля.
        float iris = p.x < 320.0 ? 297.0 : 344.5;
        float core = 1.0 - smoothstep(4.4, 9.3, abs(p.x - iris));
        float opening = smoothstep(137.4, 141.5, p.y) * (1.0 - smoothstep(146.5, 152.1, p.y));
        float shy = 1. - smoothstep(8., 14., lid);
        p.y += (1.75 * mood.x - 1.45 * glance.y * shy) * core * opening;
        p.x -= 2.5 * glance.x * shy * core * opening;
    }

    if (layer == 1 || layer == 3) {
        // Внутренние участки бровей на лице, продолжение на чёлке.
        // Применяем одно поле к обоим слоям до их независимого покачивания.
        float x = abs(p.x - 320.0);
        float brow = smoothstep(6.0, 13.0, x) * (1.0 - smoothstep(32.0, 40.0, x));
        brow *= smoothstep(109.0, 118.0, p.y) * (1.0 - smoothstep(123.0, 131.0, p.y));
        p.y += mood.y * brow * mix(2.5, 1.1, smoothstep(14.0, 35.0, x));
    }

    if (layer == 1) {
        // Уголки около (310.5, 175.5) и (330.5, 175.5).
        // Середина рта, кончик носа и контур подбородка закреплены.
        float dx = p.x - 320.5;
        float lips = smoothstep(166.5, 172.0, p.y) * (1.0 - smoothstep(177.0, 184.0, p.y));
        lips *= 1.0 - smoothstep(11.0, 18.0, abs(dx));
        p += mood.z * lips * vec2(-0.09 * dx, 1.9 * smoothstep(2.0, 11.0, abs(dx)));
    }
    return p;
}

// Тонируем только кожу под глазами. Цвет текстуры уже умножен на альфу.
vec4 cheeks(vec4 premul, vec2 p, float blush) {
    if (blush <= 0.0 || p.y < 144.0 || p.y > 174.0) return premul;
    float x = abs(p.x - 320.0);
    vec2 cheek = vec2(x - 21.5, p.y - 158.8);
    cheek.y += 0.105 * cheek.x;
    cheek /= vec2(14.3, 7.4);
    vec2 bridge = vec2(x, p.y - 159.2) / vec2(26.0, 6.3);
    float warmth = 0.47 * exp(-dot(cheek, cheek)) + 0.265 * exp(-dot(bridge, bridge));
    float edge = (1.0 - smoothstep(29.5, 36.0, x)) * (1.0 - smoothstep(10.0, 15.0, abs(p.y - 159.0)));
    float strokes = smoothstep(.74, 1., cos(2.23 * (p.x + .42 * p.y)));
    warmth += .105 * strokes * exp(-1.6 * dot(cheek, cheek));
    vec3 rose = vec3(1.0, 0.32, 0.39) * premul.a;
    return vec4(mix(premul.rgb, rose, blush * warmth * edge), premul.a);
}
