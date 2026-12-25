# Dashboard: a grid of six glass widgets, dropped from the top edge
Unit 160, gap 12, six columns by two rows = 1020 x 332, centred, top at Theme.barHeight + 10.

| Widget | File | Cell | Size |
|---|---|---|---|
| Weather | Weather.qml + WeatherData.qml | col 0-1, row 0 | 332x160 |
| System | Stats.qml + StatsData.qml | col 0-1, row 1 | 332x160 |
| Calendar | Calendar.qml | col 2-3, rows 0-1 | 332x332 |
| Clock | Clock.qml | col 4, row 0 | 160x160 |
| Profile | Profile.qml | col 5, row 0 | 160x160 |
| Media | Media.qml | col 4-5, row 1 | 332x160 |

Each widget is an Item with NO glass and NO background of its own (Dashboard.qml draws the glass) and one input:
`property bool live` = the dashboard is open. It fills its cell (anchors set by Dashboard.qml), keeps 16px padding,
and runs no timer, process or animation unless `live`. Corner radius of a cell is 28.
Look: macOS widgets. One strong element per widget, few words, no boxes inside boxes.
Text on glass: Theme.text, secondary Theme.dim. Numbers in Theme.display with tabular figures.
