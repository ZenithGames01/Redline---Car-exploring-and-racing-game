#define _POSIX_C_SOURCE 200809L
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

enum { PORT = 34379, FORCE_CAP = 4915, EFFECT_MS = 150, WATCHDOG_MS = 120 };
static volatile sig_atomic_t interrupted;

static void interrupt(int signal_number)
{
    (void)signal_number;
    interrupted = 1;
}

static bool is_evdev_path(const char *path)
{
    const char prefix[] = "/dev/input/event";
    const size_t prefix_length = sizeof prefix - 1;
    if (strncmp(path, prefix, prefix_length) != 0)
        return false;
    const char *suffix = path + prefix_length;
    return *suffix != '\0' && suffix[strspn(suffix, "0123456789")] == '\0';
}

static int open_device(const char *path)
{
    if (!is_evdev_path(path)) {
        fprintf(stderr, "Choose a specific /dev/input/eventN device.\n");
        return -1;
    }

    int device = open(path, O_RDWR | O_CLOEXEC);
    if (device < 0) {
        perror(path);
        return -1;
    }

    uint8_t effects[(FF_MAX + 8) / 8] = {0};
    if (ioctl(device, EVIOCGBIT(EV_FF, sizeof effects), effects) < 0 ||
        !(effects[FF_CONSTANT / 8] & (1U << (FF_CONSTANT % 8)))) {
        fprintf(stderr, "%s does not expose Linux constant-force feedback.\n", path);
        close(device);
        return -1;
    }
    return device;
}

static int open_receiver(void)
{
    int receiver = socket(AF_INET, SOCK_DGRAM | SOCK_CLOEXEC, 0);
    if (receiver < 0) {
        perror("socket");
        return -1;
    }
    struct sockaddr_in address = {
        .sin_family = AF_INET,
        .sin_port = htons(PORT),
        .sin_addr.s_addr = htonl(INADDR_LOOPBACK),
    };
    if (bind(receiver, (struct sockaddr *)&address, sizeof address) < 0) {
        perror("bind 127.0.0.1:34379");
        close(receiver);
        return -1;
    }
    return receiver;
}

static bool play(int device, int id, int on)
{
    struct input_event event = {.type = EV_FF, .code = id, .value = on};
    if (write(device, &event, sizeof event) != sizeof event) {
        perror("write force feedback");
        return false;
    }
    return true;
}

static bool apply(int device, struct ff_effect *effect, int force)
{
    if (device < 0) {
        printf("force %d\n", force);
        fflush(stdout);
        return true;
    }
    if (force == 0)
        return play(device, effect->id, 0);

    effect->u.constant.level = force;
    if (ioctl(device, EVIOCSFF, effect) < 0) {
        perror("EVIOCSFF update");
        return false;
    }
    return play(device, effect->id, 1);
}

static bool read_force(int receiver, int *force)
{
    uint8_t packet[5];
    ssize_t length = recv(receiver, packet, sizeof packet, 0);
    if (length != 4 || packet[0] != 'R' || packet[1] != 'L' ||
        packet[2] != 1 || packet[3] > 200)
        return false;
    *force = ((int)packet[3] - 100) * FORCE_CAP / 100;
    return true;
}

static int run(int receiver, int device, struct ff_effect *effect)
{
    bool active = false;
    while (!interrupted) {
        struct pollfd descriptor = {.fd = receiver, .events = POLLIN};
        int result = poll(&descriptor, 1, WATCHDOG_MS);
        if (result < 0) {
            if (errno == EINTR)
                continue;
            perror("poll");
            return 1;
        }
        if (result > 0 && !(descriptor.revents & POLLIN))
            return 1;
        int force = 0;
        if (result > 0)
            read_force(receiver, &force);
        if ((force != 0 || active) && !apply(device, effect, force))
            return 1;
        active = force != 0;
    }
    if (active && !apply(device, effect, 0))
        return 1;
    return 0;
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "Usage: %s /dev/input/eventN | --monitor\n", argv[0]);
        return 2;
    }

    const bool monitor = strcmp(argv[1], "--monitor") == 0;
    int device = monitor ? -1 : open_device(argv[1]);
    if (!monitor && device < 0)
        return 1;
    int receiver = open_receiver();
    if (receiver < 0) {
        if (device >= 0)
            close(device);
        return 1;
    }

    struct sigaction stop = {.sa_handler = interrupt};
    sigemptyset(&stop.sa_mask);
    sigaction(SIGINT, &stop, NULL);
    sigaction(SIGTERM, &stop, NULL);

    struct ff_effect effect = {
        .type = FF_CONSTANT,
        .id = -1,
        .direction = 0x4000,
        .replay = {.length = EFFECT_MS},
    };
    if (!monitor && ioctl(device, EVIOCSFF, &effect) < 0) {
        perror("EVIOCSFF");
        close(receiver);
        close(device);
        return 1;
    }

    puts(monitor ? "Listening without hardware output" : "Wheel adapter listening");
    fflush(stdout);
    int result = run(receiver, device, &effect);
    if (device >= 0) {
        play(device, effect.id, 0);
        ioctl(device, EVIOCRMFF, effect.id);
        close(device);
    }
    close(receiver);
    return result;
}
