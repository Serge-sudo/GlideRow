#pragma once
#include <stdbool.h>

// Starts and stops are main-thread only. The callback runs on the main queue.
// Coordinates are measured from the bottom left of the built-in trackpad.
typedef void (*EdgeFrame)(int count, double x, double y, double time);
bool EdgeStart(EdgeFrame callback);
void EdgeStop(void);
