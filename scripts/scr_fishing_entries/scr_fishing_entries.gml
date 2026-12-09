/// Fish catalog. IDs use only the species name; habitat is currently shared water.
// Replace placeholder sprites when fish artwork is ready.
// habitat is currently "water" for every fish; future water tile types can specialize it.
// tier: 5 easiest (one key), 1 hardest (five keys).
// Optional time_limit overrides the default total WASD time for this particular fish.
function scr_fishing_entries()
{
    return [
        {
            id: obj_crucian,
            name: "붕어",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_minnow,
            name: "피라미",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_loach,
            name: "미꾸라지",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_carp,
            name: "잉어",
            habitat: "water",
            tier: 4
        },
        {
            id: obj_catfish,
            name: "메기",
            habitat: "water",
            tier: 4
        },
        {
            id: obj_perch,
            name: "쏘가리",
            habitat: "water",
            tier: 3
        },
        {
            id: obj_golden_carp,
            name: "황금잉어",
            habitat: "water",
            tier: 2
        },
        {
            id: obj_king,
            name: "강의 왕",
            habitat: "water",
            tier: 1
        },
        {
            id: obj_smelt,
            name: "빙어",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_minifish,
            name: "송사리",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_bass,
            name: "배스",
            habitat: "water",
            tier: 4
        },
        {
            id: obj_bluegill,
            name: "블루길",
            habitat: "water",
            tier: 4
        },
        {
            id: obj_snakehead,
            name: "가물치",
            habitat: "water",
            tier: 3
        },
        {
            id: obj_silver_smelt,
            name: "은빛빙어",
            habitat: "water",
            tier: 2
        },
        {
            id: obj_guardian,
            name: "호수의 수호자",
            habitat: "water",
            tier: 1
        },
        {
            id: obj_anchovy,
            name: "멸치",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_goby,
            name: "망둑어",
            habitat: "water",
            tier: 5
        },
        {
            id: obj_mackerel,
            name: "고등어",
            habitat: "water",
            tier: 4
        },
        {
            id: obj_flatfish,
            name: "가자미",
            habitat: "water",
            tier: 4
        },
        {
            id: obj_bream,
            name: "도미",
            habitat: "water",
            tier: 3
        },
        {
            id: obj_tuna,
            name: "참치",
            habitat: "water",
            tier: 2
        },
        {
            id: obj_ancient,
            name: "고대어",
            habitat: "water",
            tier: 1
        }
    ];
}


