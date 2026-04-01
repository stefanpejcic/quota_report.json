#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <time.h>
#include <sys/file.h>

#define MAX_USERS     4096
#define MAX_USERNAME  64
#define PASSWD_FILE   "/etc/passwd"
#define OUTPUT_FILE   "/etc/openpanel/openpanel/quota_report.json"
#define LOCK_FILE     "/var/lock/quota_report.lock"

typedef struct {
    char username[MAX_USERNAME];
    int  uid;
} UserEntry;

static UserEntry uid_map[MAX_USERS];
static int       uid_map_count = 0;

/* Returns uid for username, or -1 if not found */
static int lookup_uid(const char *username) {
    for (int i = 0; i < uid_map_count; i++) {
        if (strcmp(uid_map[i].username, username) == 0)
            return uid_map[i].uid;
    }
    return -1;
}

/* Load all users with uid >= 1000 from /etc/passwd */
static void load_passwd(void) {
    FILE *fp = fopen(PASSWD_FILE, "r");
    if (!fp) { perror("fopen /etc/passwd"); exit(1); }

    char line[512];
    while (fgets(line, sizeof(line), fp)) {
        /* Format: username:x:uid:gid:gecos:home:shell */
        char *tok = strtok(line, ":");
        if (!tok) continue;
        char username[MAX_USERNAME];
        strncpy(username, tok, MAX_USERNAME - 1);
        username[MAX_USERNAME - 1] = '\0';

        tok = strtok(NULL, ":"); /* skip 'x' */
        tok = strtok(NULL, ":"); /* uid */
        if (!tok) continue;
        int uid = atoi(tok);
        if (uid < 1000) continue;
        if (uid_map_count >= MAX_USERS) break;

        strncpy(uid_map[uid_map_count].username, username, MAX_USERNAME - 1);
        uid_map[uid_map_count].uid = uid;
        uid_map_count++;
    }
    fclose(fp);
}

int main(int argc, char *argv[]) {
    const char *filter_user = (argc > 1) ? argv[1] : "";

    /* --- Acquire lock (non-blocking, exit silently if busy) --- */
    int lock_fd = open(LOCK_FILE, O_CREAT | O_RDWR, 0600);
    if (lock_fd < 0) { perror("open lock"); exit(1); }
    if (flock(lock_fd, LOCK_EX | LOCK_NB) != 0) { exit(0); }

    /* --- Timestamp --- */
    char timestamp[32];
    time_t now = time(NULL);
    struct tm *utc = gmtime(&now);
    strftime(timestamp, sizeof(timestamp), "%Y-%m-%dT%H:%M:%SZ", utc);

    /* --- Load uid map --- */
    load_passwd();

    /* --- Build temp output path --- */
    char tmp_file[256];
    snprintf(tmp_file, sizeof(tmp_file), "%s.tmp", OUTPUT_FILE);

    FILE *out = fopen(tmp_file, "w");
    if (!out) { perror("fopen tmp output"); exit(1); }

    fprintf(out, "{\n  \"timestamp\": \"%s\",\n  \"users\": [\n", timestamp);

    /* --- Run repquota and parse its output --- */
    FILE *rq = popen("repquota -u / 2>/dev/null", "r");
    if (!rq) { perror("popen repquota"); fclose(out); exit(1); }

    char line[512];
    int first = 1;

    while (fgets(line, sizeof(line), rq)) {
        /* Skip comment/header lines */
        if (line[0] == '#' || line[0] == '\n' || line[0] == '\0') continue;

        /* Fields: user grace disk_used disk_soft disk_hard inodes_used inodes_soft inodes_hard */
        char user[MAX_USERNAME], grace[16];
        long disk_used, disk_soft, disk_hard;
        long inodes_used, inodes_soft, inodes_hard;

        int parsed = sscanf(line,
            "%63s %15s %ld %ld %ld %ld %ld %ld",
            user, grace,
            &disk_used, &disk_soft, &disk_hard,
            &inodes_used, &inodes_soft, &inodes_hard);

        if (parsed != 8) continue;
        if (strcmp(grace, "--") != 0) continue; /* only lines with '--' status */

        int uid = lookup_uid(user);
        if (uid < 0) continue;

        if (filter_user[0] != '\0' && strcmp(user, filter_user) != 0) continue;

        if (!first) fprintf(out, ",\n");
        first = 0;

        fprintf(out,
            "    {\"username\":\"%s\",\"uid\":%d,\"home_path\":\"/home/%s/\","
            "\"disk_used\":%ld,\"disk_soft\":%ld,\"disk_hard\":%ld,"
            "\"inodes_used\":%ld,\"inodes_soft\":%ld,\"inodes_hard\":%ld}",
            user, uid, user,
            disk_used, disk_soft, disk_hard,
            inodes_used, inodes_soft, inodes_hard);
    }
    pclose(rq);

    fprintf(out, "\n  ]\n}\n");
    fclose(out);

    /* --- Atomic replace --- */
    if (rename(tmp_file, OUTPUT_FILE) != 0) {
        perror("rename");
        exit(1);
    }

    /* --- Output result --- */
    if (filter_user[0] != '\0') {
        /* Print only the matching user's JSON object */
        FILE *in = fopen(OUTPUT_FILE, "r");
        if (!in) { perror("fopen output"); exit(1); }
        int found = 0;
        while (fgets(line, sizeof(line), in)) {
            if (!found && strstr(line, "\"username\"") && strstr(line, filter_user)) {
                found = 1;
            }
            if (found) {
                printf("%s", line);
                if (strchr(line, '}')) break;
            }
        }
        fclose(in);
    } else {
        FILE *in = fopen(OUTPUT_FILE, "r");
        if (!in) { perror("fopen output"); exit(1); }
        while (fgets(line, sizeof(line), in)) {
            printf("%s", line);
        }
        fclose(in);
    }

    flock(lock_fd, LOCK_UN);
    close(lock_fd);
    return 0;
}
