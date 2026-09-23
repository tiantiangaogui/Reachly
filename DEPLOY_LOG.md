# Reachly 发布台账

> 每行 = 一次线上发布。回滚就是按这里的**提交**重新构建发布。
>
> 记录方式：`python _tools/release_web.py --record <访问链接>`
> （**部署成功之后**再记，否则台账会变成假账，回滚按它 checkout 会跑偏。）

| 时间 | 提交 | 入口 | 链接 |
|---|---|---|---|
| 2026-09-23 10:05 | `454906e` | `main.1067ba8e220a5a42.js` | https://reachly-live.app.workbuddy.host/ |

## 备注

- 首次入库（`ea8fba4`）之前的线上版本无可追溯记录 —— 那时没有版本控制，
  这也是引入本台账的原因。
- 线上入口**每次构建都会改名**（`main.<内容哈希>.js`）：CloudStudio 的边缘节点
  按路径缓存且忽略查询串，入口名不变就永远拿到旧产物。所以「线上跑的是哪一版」
  只能靠这一列对账，不能靠肉眼。
- 核对方法：`curl -s https://reachly-live.app.workbuddy.host/ | grep -o "main\.[0-9a-f]*\.js"`
  与本地 `reachly_app/build/web/` 里的文件名比对，必要时再比 sha256。
