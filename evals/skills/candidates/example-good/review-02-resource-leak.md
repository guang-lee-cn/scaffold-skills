P1 src/config.py:2 文件句柄泄漏：异常路径不会关闭 f。
证据：json.load 抛异常时 f 未关闭；长期运行会耗尽 fd。
复现：传入非法 JSON，重复调用，观察 fd 增长。
修复：用 with open(...) 或 try/finally；补异常用例。
