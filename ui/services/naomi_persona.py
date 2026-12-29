"""Persona and bounded, chronological context. No tools or external memory."""
DEFAULT = ("Ты настольная собеседница. Отвечай тепло, кратко и по делу на языке пользователя. "
           "Ты можешь только общаться. Не утверждай, что видишь экран или выполняешь действия.")


def conversation(ai, persona, history, user):
    system = (f"Твоё имя — {persona['name']}. Имя собеседника — {persona['user']}.\n"
              + (persona["prompt"].strip() or DEFAULT))
    # Conservative UTF-8 byte budget, with space for role markers and the template.
    def cost(text):
        return len(text.encode()) + 16

    left = ai["context"] - ai["max_tokens"] - 32 - cost(system) - cost(user["text"])
    if left < 0:
        raise ValueError("Сократите сообщение или промпт либо увеличьте размер контекста")
    past = []
    for question, answer in history.turns(user["id"]):
        left -= cost(question) + cost(answer)
        if left < 0:
            break
        past.extend([("assistant", answer), ("user", question)])
    rows = [("system", system), *reversed(past), ("user", user["text"])]
    return [{"role": role, "content": text} for role, text in rows]
