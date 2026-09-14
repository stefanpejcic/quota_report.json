# quota_report.json
Generate JSON report from repquota output


Compile:
```bash
gcc -O2 -o quota_report quota_report.c
```

Run:
```bash
./quota_report
{
  "timestamp": "2026-04-01T09:35:25Z",
  "users": [
    {"username":"stefan","uid":1000,"home_path":"/home/stefan/","disk_used":269744,"disk_soft":5120000,"disk_hard":5120000,"inodes_used":130,"inodes_soft":1000000,"inodes_hard":1000000},
    {"username":"pejcic","uid":1001,"home_path":"/home/pejcic/","disk_used":550216,"disk_soft":5120000,"disk_hard":5120000,"inodes_used":143,"inodes_soft":1000000,"inodes_hard":1000000},
    {"username":"demo","uid":1002,"home_path":"/home/demo/","disk_used":4138192,"disk_soft":10240000,"disk_hard":10240000,"inodes_used":74889,"inodes_soft":1000000,"inodes_hard":1000000}
  ]
}
```

---

This script was developed for [the OpenPanel project](https://openpanel.com) and is used by the [`opencli user-quota` command](https://github.com/stefanpejcic/opencli/blob/podman/user/quota.sh).
