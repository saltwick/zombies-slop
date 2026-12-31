"""Lazy greedy set cover. Each bit is one equal-area surface sample."""
import heapq
import math


def cover(masks, target, minimum):
    todo = [(-m.bit_count(), i) for i, m in enumerate(masks)]
    heapq.heapify(todo)
    possible = 0
    for m in masks:
        possible |= m
    goal = math.ceil(possible.bit_count() * target)
    seen = 0
    selected = []
    while todo and seen.bit_count() < goal:
        _, i = heapq.heappop(todo)
        gain = (masks[i] & ~seen).bit_count()
        # Gain can only decrease. Re-score competitors only when they could win.
        if todo and (-gain, i) > todo[0]:
            heapq.heappush(todo, (-gain, i))
        elif gain < minimum:
            break
        else:
            selected.append(i)
            seen |= masks[i]

    # Remove any view we can spare without falling below the achieved goal.
    goal = min(goal, seen.bit_count())
    before = []
    seen = 0
    for i in selected:
        before.append(seen)
        seen |= masks[i]
    keep = []
    after = 0
    for i, earlier in zip(reversed(selected), reversed(before)):
        if (earlier | after).bit_count() < goal:
            keep.append(i)
            after |= masks[i]
    return keep[::-1], possible
