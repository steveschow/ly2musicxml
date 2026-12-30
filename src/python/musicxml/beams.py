"""Finds what each beam does at each note under it."""


def beam_levels(sides):
    """Returns the levels of the beam at each note under it.

    sides: for each note the numbers of beams to its left and to its right
    What has no counterpart at the next note is a hook.
    """
    result = []

    for index, (left, right) in enumerate(sides):
        before = sides[index - 1][1] if index > 0 else 0
        is_last = index == len(sides) - 1
        after = 0 if is_last else sides[index + 1][0]
        levels = []

        for level in range(max(left, right)):
            joins_left = level < min(left, before)
            joins_right = level < min(right, after)

            if joins_left and joins_right:
                levels.append("continue")
            elif joins_left:
                levels.append("end")
            elif joins_right:
                levels.append("begin")
            elif level < right and not is_last:
                levels.append("forward hook")
            else:
                levels.append("backward hook")

        result.append(levels)

    return result
