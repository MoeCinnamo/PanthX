#ifndef APP_HELP_H
#define APP_HELP_H

#include <stdbool.h>
#include <stdio.h>

// 检查包含程序名的 argc 和 argv. 仅无参数或单个帮助命令返回 true, 不保留参数.
bool app_Help_isRequest(int argc, char *const argv[]);

// 向调用方持有的 output 写入英文帮助并刷新. 成功返回 0, 写入或刷新失败返回 -1.
int app_Help_printUsage(FILE *output);

#endif
