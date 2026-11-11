"""Hand-finished 16x24 frames for the gate A guard (fictional, display only), drawn pixel by pixel over the Agent
Sprite Forge reduction in ../frames/guard/raw (silhouette and colours from the approved master, take 1).
One char = one pixel: '#' ink 222034 | 'k' 3f3f55 | 'h' grey hair 696a6a | 'g' buckle 9b9c91 | 's' skin f1c9a0 |
'S' skin shade d7a17d | 'L' shirt 8bbbc1 | 'C' shirt shade 558999 | 'n' navy cap/epaulettes/trousers 35566b |
'y' cap badge e5ac69 | '.' transparent. Right is the left view mirrored."""

PALETTE = {"#": "222034", "k": "3f3f55", "h": "696a6a", "g": "9b9c91", "s": "f1c9a0", "S": "d7a17d",
           "L": "8bbbc1", "C": "558999", "n": "35566b", "y": "e5ac69"}

TROUSERS = [
    "....#nnnnnn#....",
    "....#nnnnnn#....",
    "....#nn##nn#....",
    "....#nn##nn#....",
    "....#nn##nn#....",
    "....#nk##kn#....",
    "...####..####...",
    "................",
]

GUARD = {
    "down": [
        "................",
        "....########....",
        "...#nnnnnnnn#...",
        "...#nnnyynnn#...",
        "..############..",
        "...#hssssssh#...",
        "...#hs#ss#sh#...",
        "...#ssssssss#...",
        "...#sskkkkss#...",
        "....#ssSSss#....",
        ".....##ss##.....",
        "...#nLLLLLLn#...",
        "..#LLCLLLLCLL#..",
        "..#sLLLLLLLLs#..",
        "..#sLLLLLLLLs#..",
        "..#S###g####S#..",
    ] + TROUSERS,
    "up": [
        "................",
        "....########....",
        "...#nnnnnnnn#...",
        "...#nnnnnnnn#...",
        "...##########...",
        "...#hhhhhhhh#...",
        "...#hhhhhhhh#...",
        "...#shhhhhhs#...",
        "....#hhhhhh#....",
        "....#ssssss#....",
        ".....##ss##.....",
        "...#nLLLLLLn#...",
        "..#LLLLLLLLLL#..",
        "..#sLLLLLLLLs#..",
        "..#sLLLLLLLLs#..",
        "..#S########S#..",
    ] + TROUSERS,
    "left": [
        "................",
        ".....########...",
        "....#nnnnnnnn#..",
        "....#nnyynnnn#..",
        "..###########...",
        "...#sssssshh#...",
        "...#s#ssssh#....",
        "...#ssssssh#....",
        "...#kkkssss#....",
        "....#SSsss#.....",
        ".....#sss#......",
        ".....#LLLn#.....",
        "....#LLCLLL#....",
        "....#sLLLLL#....",
        "....#sLLLLL#....",
        "....#S##g###....",
        ".....#nnnn#.....",
        ".....#nnnn#.....",
        ".....#nnnn#.....",
        ".....#nn#n#.....",
        ".....#nn#n#.....",
        ".....#kn#k#.....",
        "....###.###.....",
        "................",
    ],
}
