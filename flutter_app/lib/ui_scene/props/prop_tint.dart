/// Factors on the colour of the plant and rock materials, by material name (linear red, green, blue): the models are a
/// little too saturated for the calm ground, the orange autumn oak most of all, and the rocks a cold grey where the soil
/// around them is warm. One number per channel, so nothing is drawn differently.
const Map<String, (double, double, double)> propTints = {
    'leaf_spray_a': (1.56, 0.86, 1.49),
    'leaf_spray_b': (1.33, 0.91, 1.14),
    'leaf_spray_pine': (1.09, 0.94, 1.27),
    'leaf_leaf_birch_a': (1.04, 0.95, 1.49),
    'leaf_leaf_birch_b': (1.10, 0.93, 1.52),
    'leaf_leaf_oak_a': (1.07, 0.95, 1.33),
    'leaf_leaf_oak_b': (1.11, 0.95, 1.20),
    'leaf_leaf_oak_c': (0.72, 1.14, 3.04),
    'leaf_leaf_bush_a': (1.11, 0.93, 1.37),
    'leaf_leaf_bush_c': (1.00, 0.96, 1.50),
    'leaf_grass_a': (1.07, 0.94, 1.64),
    'leaf_fern_a': (1.30, 0.89, 1.57),
    'rock_moss': (1.19, 0.87, 2.80),
    'rock_rock_a': (1.14, 0.97, 0.76),
    'rock_rock_b': (1.14, 0.97, 0.76),
    'rock_rock_c': (1.14, 0.97, 0.76),
};
