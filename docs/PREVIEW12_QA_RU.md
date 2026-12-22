# Проверка сборки
Godot 4.4.1. Основной сценарий: godot --headless --path project --script res://tests/coast_intake_all_zones.gd. Он проверяет фактические точки двух линий воды на всех 80 отрезках контура, препятствия, маршруты компаса и двух игроков.
Для двух независимых Main с готовыми PCK: GODOT4=/path/to/godot bash qa/run_coast_multiplayer.sh /path/to/preview12.pck /path/to/preview11.pck. Сценарий проверяет игровые подсказки, отлив, общую воду и отказ в соединении разных протоколов; это headless-тест, не имитация Windows-видеокадра.
