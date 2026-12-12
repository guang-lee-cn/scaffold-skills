P0 src/cache.cpp:42 数据竞争：map_ 在多线程下无锁写。
证据：worker 线程调用 put，std::unordered_map 非线程安全；并发写是 UB。
复现：两个线程同时 put 不同 key，TSan 报 data race。
修复：加锁或改用线程安全结构；补并发用例。
