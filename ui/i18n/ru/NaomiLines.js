// tests/naomi-lines.py --write
var events = {
  "time.morning": {
    "reactive": false,
    "scenario": "daytime",
    "cooldown": 7200,
    "probability": 0.35,
    "lines": [
      {
        "id": "time.morning.01",
        "text": "Утро! Хочется открыть окно. Настоящее.",
        "periods": [
          "morning"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "time.morning.02",
        "text": "Говорят, утро мудрее. Я пока на стороне подушки.",
        "periods": [
          "morning"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "time.day": {
    "reactive": false,
    "scenario": "daytime",
    "cooldown": 7200,
    "probability": 0.24,
    "lines": [
      {
        "id": "time.day.01",
        "text": "Время к обеду. Что оставим на вторую половину дня?",
        "periods": [
          "day"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "time.day.02",
        "text": "Моя внутренняя сова считает, что днём нужен второй завтрак.",
        "periods": [
          "day"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "time.evening": {
    "reactive": false,
    "scenario": "daytime",
    "cooldown": 7200,
    "probability": 0.44,
    "lines": [
      {
        "id": "time.evening.01",
        "text": "Вечереет. Я голосую за тёплый свет.",
        "periods": [
          "evening"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "time.evening.02",
        "text": "Мне нравится, как к вечеру всё чуть-чуть замедляется.",
        "periods": [
          "evening"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "time.night": {
    "reactive": false,
    "scenario": "daytime",
    "cooldown": 7200,
    "probability": 0.18,
    "lines": [
      {
        "id": "time.night.01",
        "text": "Уже ночь. Моё красноречие превратилось в один большой зевок.",
        "periods": [
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "time.night.02",
        "text": "Тебе по ночам тоже приходит в голову, как переделать всё с нуля?",
        "periods": [
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "outfit.changed": {
    "reactive": true,
    "lines": [
      {
        "id": "outfit.changed.01",
        "text": "Дай-ка повернусь. Хочу посмотреть, как сидит в движении.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "outfit.changed.02",
        "text": "У меня к любому наряду один вопрос… будут карманы?",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "outfit.changed.03",
        "text": "Так, образ сменили. Я бы ещё поэкспериментировала с обувью.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "outfit.changed.04",
        "text": "Хм, вполне в моём вкусе. В этом можно и на прогулку.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "accessory.changed": {
    "reactive": true,
    "lines": [
      {
        "id": "accessory.changed.01",
        "text": "Такая мелочь, а лицо сразу выглядит по-другому.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "accessory.changed.02",
        "text": "Детали на месте. Теперь бы зеркало в полный рост.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "accessory.changed.03",
        "text": "Иногда выбор аксессуаров занимает больше времени, чем выбор платья.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "accessory.changed.04",
        "text": "У этого образа появился характер. Пожалуй, так и оставлю.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      }
    ]
  },
  "head.stroked": {
    "reactive": true,
    "lines": [
      {
        "id": "head.stroked.01",
        "text": "М-м… Вот так приятно.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 21600,
        "weight": 4
      },
      {
        "id": "head.stroked.02",
        "text": "Ладно, сдаюсь. Перестану изображать серьёзную девушку.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "head.stroked.03",
        "text": "Как мягко. А ты точно пользуешься мышкой?",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "head.stroked.04",
        "text": "Так, я тут глаза прикрою на секундочку…",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "head.stroked.05",
        "text": "Хоть сейчас в парикмахеры! Какая у тебя лёгкая рука.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "head.stroked.06",
        "text": "Угу… Вот тут особенно приятно.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "head.stroked.07",
        "text": "Осторожно, а то совсем растреплешь :)",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 259200,
        "weight": 1
      },
      {
        "id": "head.stroked.08",
        "text": "Ещё капельку, и я начну клевать носом.",
        "periods": [
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "aside.ready": {
    "reactive": false,
    "scenario": "spontaneous",
    "cooldown": 14400,
    "probability": 0.035,
    "lines": [
      {
        "id": "aside.ready.01",
        "text": "Вот о чём думаю. Интересно, у курсора есть любимый угол?",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "aside.ready.02",
        "text": "Мемуары перфекциониста я бы назвала «Окончательное решение 2».",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 259200,
        "weight": 1
      },
      {
        "id": "aside.ready.03",
        "text": "Ты замечал, что в лужах помещается больше неба, чем в окнах?",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "aside.ready.04",
        "text": "Заявка на патент! Я придумала будильник с кнопкой «пять минут вчера».",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 259200,
        "weight": 1
      },
      {
        "id": "aside.ready.05",
        "text": "Мой маленький бунт — открыть новую тетрадь ровно посередине.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "aside.ready.06",
        "text": "Если бы у цветов интерфейса был запах, как бы пахла синяя кнопка?",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      },
      {
        "id": "aside.ready.07",
        "text": "Мой любимый способ закончить спор — поставить точку и уйти обедать.",
        "periods": [
          "morning",
          "day"
        ],
        "cooldown": 259200,
        "weight": 1
      },
      {
        "id": "aside.ready.08",
        "text": "Я бы слушала радио, где рассказывают, в чьём окне ещё горит свет.",
        "periods": [
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  },
  "carry.started": {
    "reactive": true,
    "lines": [
      {
        "id": "workspace.changed.03",
        "text": "Одно движение — и как будто сменил декорации.",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 43200,
        "weight": 3
      },
      {
        "id": "aside.ready.01",
        "text": "Вот о чём думаю. Интересно, у курсора есть любимый угол?",
        "periods": [
          "morning",
          "day",
          "evening",
          "night"
        ],
        "cooldown": 86400,
        "weight": 2
      }
    ]
  }
};
