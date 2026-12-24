#import "../Sources/TouchBridge.m"
#include <assert.h>

int main(int argc, const char **argv) {
    @autoreleasepool {
        Contact fingers[3] = {
            {.phase=3, .x=0.25f, .y=0.125f},
            {.phase=4, .x=0.75f, .y=0.875f},
            {.phase=4, .x=0.20f, .y=0.8f}
        };
        assert(decode(NULL, 0, 0).count == 0);
        Sample left = decode(fingers, 1, 3);
        assert(left.count == 1 && left.x == 0.25 && left.y == 0.125 && left.time == 3);
        Sample pair = decode(fingers, 2, 4);
        assert(pair.count == 2 && pair.x == 0.5 && pair.y == 0.5);
        assert(decode(fingers, 3, 0).count == 3);
        fingers[0].phase = 5;
        assert(decode(fingers, 2, 0).x == 0.75);
        assert(decode(fingers, 1, 0).count == 0);
        fingers[1].x = NAN;
        assert(decode(fingers, 2, 0).count == 3);
        assert(decode(NULL, 1, 0).count == 3);
        assert(decode(fingers, 13, 0).count == 3);
        assert(frame(NULL, fingers, 1, 0, 0) == 0);
        puts("Passed synthetic contact decoding and lift checks.");
        // Optional read-only device check. Never register or start a touch stream.
        if (argc == 2 && strcmp(argv[1], "--probe") == 0) {
            assert(loadAPI());
            CFArrayRef list = mt.list();
            bool found = builtInPad(list) != NULL;
            if (list) CFRelease(list);
            puts(found ? "Built-in trackpad found." : "No built-in trackpad found.");
            return found ? 0 : 1;
        }
    }
}
