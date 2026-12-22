## mac (macos Version 27.2.1 (Build 26B131), viewport [800.0, 600.0])

| Scenario | Frames A / B | p95 frame ms A / B | p99 frame ms A / B | max build ms A / B | wall ms A / B | >8.3 ms frames A / B |
| --- | --- | --- | --- | --- | --- | --- |
| first_frame_fixed | 1 / 1 | 212.6 / 66.1 | 212.6 / 66.1 | 212.6 / 24.3 | 221.1 / 26.1 | 1 / 1 |
| fling_fixed | 443 / 444 | 2.3 / 1.0 | 4.0 / 1.2 | 4.4 / 1.4 | – / – | 2 / 0 |
| sustained_fixed | 362 / 363 | 2.5 / 2.2 | 3.1 / 2.5 | 5.0 / 2.6 | – / – | 1 / 0 |
| jump_fixed | 5 / 5 | 20.3 / 20.7 | 20.3 / 20.7 | 20.3 / 20.7 | max 26.6 / max 24.5 | 3 / 5 |
| fling_up_fixed | 222 / 222 | 3.4 / 3.0 | 4.1 / 3.6 | 4.3 / 3.7 | – / – | 1 / 1 |
| reorder_fixed | 4 / 3 | 226.8 / 20.6 | 226.8 / 20.6 | 226.8 / 20.6 | max 229.5 / max 27.1 | 3 / 3 |
| first_frame_content | 1 / 1 | 252.6 / 6.3 | 252.6 / 6.3 | 252.6 / 6.3 | 278.2 / 29.1 | 1 / 0 |
| fling_content | 444 / 582 | 2.6 / 2.8 | 2.9 / 3.2 | 3.5 / 3.5 | – / – | 1 / 1 |
| sustained_content | 362 / 362 | 2.2 / 3.0 | 3.7 / 3.6 | 4.2 / 3.6 | – / – | 1 / 0 |
| jump_content | 5 / 5 | 12.8 / 14.7 | 12.8 / 14.7 | 12.8 / 14.7 | max 21.4 / max 20.9 | 5 / 4 |
| fling_up_content | 222 / 293 | 2.5 / 2.5 | 2.7 / 3.0 | 3.0 / 3.3 | – / – | 1 / 1 |
| reorder_content | 3 / 3 | 251.2 / 9.2 | 251.2 / 9.2 | 251.2 / 9.2 | max 269.3 / max 29.1 | 3 / 1 |

| Memory (RSS MB) | A | B |
| --- | --- | --- |
| With data, before grid | 126.7 | 125.8 |
| first_frame_fixed | 355.1 | 160.0 |
| memory_fixed | 425.1 | 179.0 |
| first_frame_content | 435.6 | 194.5 |
| memory_content | 431.6 | 201.8 |
| Peak (maxRss) | 623.0 | 216.6 |

