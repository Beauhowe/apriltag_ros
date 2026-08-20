# AprilTag ROS 2 节点

[English](README.md) | 简体中文

该 ROS 2 节点使用 AprilTag 库检测图像中的 AprilTag，并发布标签位姿、ID 和其他检测信息。

有关 AprilTag、论文和参考实现的更多信息，请访问：https://april.eecs.umich.edu/software/apriltag.html

## 源码依赖

将本仓库克隆到 ROS 2 工作区的源码目录后，运行辅助脚本，把 `apriltag`、`apriltag_msgs` 和用于图像去畸变的 `image_pipeline` 源码克隆到 `apriltag_ros` 的同级目录：

```sh
./apriltag_ros/fetch_dependencies.sh
```

脚本会检出 `apriltag` v3.4.5、`apriltag_msgs` 2.0.2 和 `image_pipeline` 的 ROS 2 Humble 分支。目标目录中已经存在 Git 仓库时，脚本会直接跳过，因此可以重复执行，不会覆盖本地修改。

## 从源码编译（ROS 2 Humble）

以下命令假设本仓库位于 ROS 2 工作区的 `src/apriltag_ros`。执行前，请把 `APRILTAG_WS` 设置为实际工作区路径：

```sh
export APRILTAG_WS=/path/to/ros2_ws
source /opt/ros/humble/setup.bash

cd "${APRILTAG_WS}/src"
./apriltag_ros/fetch_dependencies.sh

cd "${APRILTAG_WS}"
rosdep install \
    --from-paths src/apriltag src/apriltag_msgs src/apriltag_ros \
                 src/image_pipeline/image_proc \
                 src/image_pipeline/tracetools_image_pipeline \
    --ignore-src -r -y --rosdistro humble
colcon build --symlink-install --packages-up-to apriltag_ros image_proc
source "${APRILTAG_WS}/install/setup.bash"
```

`--packages-up-to` 会按照依赖顺序编译 `apriltag`、`apriltag_msgs`、`apriltag_ros` 和 `image_proc` 去畸变节点。每次打开新终端后，都需要重新设置 `APRILTAG_WS`，并依次加载 `/opt/ros/humble/setup.bash` 和 `${APRILTAG_WS}/install/setup.bash`。

## 话题

### 订阅话题

节点通过 `image_transport::CameraSubscriber` 订阅 `image_rect` 话题中的校正图像。具体话题取决于 `image_transport` 参数选择的传输方式（`raw` 或 `compressed`）：

- `image_rect`（`raw`，类型：`sensor_msgs/msg/Image`）
- `image_rect/compressed`（`compressed`，类型：`sensor_msgs/msg/CompressedImage`）
- `camera_info`（类型：`sensor_msgs/msg/CameraInfo`）

### 发布话题

- `/tf`（类型：`tf2_msgs/msg/TFMessage`）
- `detections`（类型：`apriltag_msgs/msg/AprilTagDetectionArray`）

节点使用 `CameraInfo` 中的相机内参矩阵 `P`，根据单应矩阵 `H` 计算标签位姿 `T`。输入图像和相机内参必须具有一致的时间戳。

标签位姿发布到标准 TF 话题 `/tf`。消息头沿用输入图像的消息头，`child_frame_id` 默认采用 `tag<family>:<id>` 格式（例如 `tag36h11:0`），也可以在配置文件中指定名称。检测结果通过 `AprilTagDetectionArray` 发布，其中包含原始单应矩阵、汉明距离 `hamming` 和检测置信度 `decision_margin`。

## 参数配置

节点通过 YAML 文件配置。完整的 ROS YAML 参数语法请参考：https://github.com/ros2/rcl/tree/master/rcl_yaml_param_parser

配置文件格式如下：

```yaml
apriltag:                 # 节点名称
  ros__parameters:
    # 基础配置（默认值）
    image_transport: raw  # 图像传输方式："raw" 或 "compressed"
    family: 36h11         # 标签码族，例如 16h5、25h9、36h11
    size: 1.0             # 默认标签边长，单位：米
    profile: false        # 是否在终端输出性能分析信息

    # 检测器调优参数（默认值）
    max_hamming: 0        # 允许的最大汉明距离（纠错位数）
    detector:
      threads: 1          # 线程数
      decimate: 2.0       # 四边形检测时的图像降采样系数
      blur: 0.0           # 高斯模糊 sigma
      refine: 1           # 是否将边缘调整到强梯度位置
      sharpening: 0.25    # 解码图像锐化系数
      debug: 0            # 是否将调试图像写入当前工作目录

    pose_estimation_method: "pnp" # 位姿估计方法

    # 可选：指定需要发布的标签
    # 设置后，frames 和 sizes 的长度必须与 ids 相同，或者为空。
    tag:
      ids:    [<id1>, <id2>, ...]         # 需要发布的标签 ID
      frames: [<frame1>, <frame2>, ...]   # 对应的 TF 子坐标系名称
      sizes:  [<size1>, <size2>, ...]     # 每个标签的边长，会覆盖默认 size
```

`family` 用于指定检测器使用的标签码族，可选值包括 `16h5`、`25h9`、`36h11`、`Circle21h7`、`Circle49h12`、`Custom48h12`、`Standard41h12` 和 `Standard52h13`。`size` 是正方形标签的实际边长，单位为米。

`tag.ids` 可以限制只发布指定 ID 的标签。每个标签可以通过 `tag.frames` 设置 TF 子坐标系名称，并通过 `tag.sizes` 设置单独的实际边长。`frames` 和 `sizes` 必须与 `ids` 长度相同，也可以保持为空。没有单独设置时，节点使用 `tag<family>:<id>` 作为坐标系名称，并使用默认 `size`。

其他参数使用 AprilTag 库中的默认值。更详细的说明请参考 `apriltag.h`。

[tags_36h11.yaml](cfg/tags_36h11.yaml) 提供了一个发布指定 36h11 标签位姿的配置示例。

## 节点使用

### 独立可执行节点

首先启动相机驱动，使用 `ros2 topic list` 找到校正图像和与其匹配的 `CameraInfo` 话题。随后启动 `apriltag_node`；如果实际相机话题不同，请替换下面两个示例话题：

```sh
source /opt/ros/humble/setup.bash
source "${APRILTAG_WS}/install/setup.bash"

ros2 run apriltag_ros apriltag_node --ros-args \
    -r image_rect:=/camera/image_rect \
    -r camera_info:=/camera/camera_info \
    --params-file "$(ros2 pkg prefix apriltag_ros)/share/apriltag_ros/cfg/tags_36h11.yaml"
```

输入图像必须已经校正，其分辨率和时间戳必须与所选 `CameraInfo` 一致。启动前，根据实际打印的标签修改 [tags_36h11.yaml](cfg/tags_36h11.yaml)：

- `family`：标签码族，例如 `36h11`。
- `size`：标签实际边长，单位为米；该值决定 TF 平移量的尺度。
- `tag.ids`：需要发布的标签 ID。设置为空列表（`[]`）可接受所有检测到的 ID。
- `tag.frames`：可选的 TF 子坐标系名称；设置后，长度必须与 `tag.ids` 一致。
- `tag.sizes`：可选的逐标签边长；设置后，长度必须与 `tag.ids` 一致。
- `qos_profile`：如果相机使用 Best Effort 可靠性发布图像，而节点在 `default` 模式下收不到图像，请改为 `sensor_data`。

可以使用以下命令确认节点状态并检查输出：

```sh
ros2 node info /apriltag
ros2 topic hz /detections
ros2 topic echo /detections
ros2 run tf2_ros tf2_echo camera_color_optical_frame tag_0
```

请将 `camera_color_optical_frame` 和 `tag_0` 替换为图像消息头中的坐标系以及配置的标签坐标系。如果已经发布检测结果但没有 TF，请检查 `CameraInfo` 是否包含有效标定参数，并确认 `pose_estimation_method` 不为空。

### 组件节点

本项目还提供了组件节点，可以与其他节点加载到同一进程中，通过进程内通信减少序列化和数据复制：

```sh
$ ros2 component types
apriltag_ros
  AprilTagNode
```

`AprilTagNode` 可以与其他组件一起加载到组件容器中。示例启动文件 [camera_36h11.launch.yml](launch/camera_36h11.launch.yml) 会将 `AprilTagNode` 与 [`camera_ros`](https://index.ros.org/p/camera_ros/) 包中的 `camera::CameraNode` 加载到同一容器，并为两个组件启用 `use_intra_process_comms`。如需使用该示例，请先安装相机包：

```sh
sudo apt install ros-$ROS_DISTRO-camera-ros
ros2 launch apriltag_ros camera_36h11.launch.yml
```
