# The local bloom starts at the expanded parent by default.
# Dots and connector lines keep showing where areas belong.

library(bloomr)

# Original geographic location (optional)
bloom_map("nj", local_origin = "original")

# Current expanded or dragged location of the selected parent (default)
bloom_map("nj", local_origin = "expanded")

# Also available for custom geography
# bloom_map(my_areas, parent = "district", id = "area_id",
#           local_origin = "expanded")
