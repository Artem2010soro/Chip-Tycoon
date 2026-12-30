---
name: thermos
description: >-
  Launch both thermo-nuclear review passes (bugs/security/anti-cheat and
  architecture/code-quality) in parallel using Antigravity subagents, then
  synthesize deduplicated findings. Use when the user asks for thermos, double
  thermo review, or a full branch/stage audit.
---

# Thermos (Параллельный двойной аудит в Antigravity)

Запускает оба жёстких ревью параллельно в отдельных контекстах субагентов Antigravity, а затем сводит результаты в единый приоритизированный вердикт.

## Порядок выполнения
1. Определи область ревью: текущие незакоммиченные изменения, конкретный этап разработки (`Этап 0..6`), ветку или указанный пользователем список файлов в `client/` и `server-side/`.
2. Собери краткую сводку измененных файлов/диффа, чтобы передать обоим аудиторам точный скоуп без догадок.
3. **В одном сообщении параллельно** вызови `invoke_subagent` дважды (`TypeName: "research"`):
   * **Субагент 1 (`Role: "Security and Anti-Cheat Auditor"`):** поручи прочитать `.agents/skills/thermo-nuclear-review/SKILL.md`, провести полный аудит изменений по всем правилам (баги, античит, рассинхрон `BackendGateway` ↔ FastAPI `schemas`, экономика, Godot UI/Safe Area, DevEx) и вернуть приоритизированные находки с точными ссылками на файлы и строки.
   * **Субагент 2 (`Role: "Architecture and Quality Auditor"`):** поручи прочитать `.agents/skills/thermo-nuclear-code-quality-review/SKILL.md`, провести ревью архитектуры и качества кода («код-дзюдо», границы слоев `ui`/`domain`/`network`, строгая типизация GDScript и Python, размер файлов, переиспользование `UiPalette`/`ThemeApplier`/`NumberFormatter`) и вернуть приоритизированные структурные рекомендации.
4. После вызова обоих `invoke_subagent` заверши ход и дождись автоматического реактивного пробуждения (не опрашивай статус в цикле).
5. Получив отчеты обоих аудиторов, синтезируй **единый сводный отчет**:
   * Дедуплицируй пересекающиеся находки (совпадение у обоих аудиторов повышает вес проблемы).
   * Разреши возможные противоречия собственным инженерным суждением, проверив код напрямую.
   * Выведи сначала общий вердикт, затем критические/высокие блокеры (`High` → `Medium` → `Code Judo / Refactoring`) с кликабельными ссылками `[basename](file:///...)`.
