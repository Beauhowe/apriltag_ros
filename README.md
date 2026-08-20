# AprilTag ROS 2 Node

[English](README.md) | [简体中文](README_CN.md)

This ROS 2 node uses the AprilTag library to detect AprilTags in images and publish their pose, id and additional metadata.

For more information on AprilTag, the paper and the reference implementation: https://april.eecs.umich.edu/software/apriltag.html

## Source dependencies

When this repository is cloned into a ROS 2 workspace source directory, run the helper script to clone `apriltag`, `apriltag_msgs`, and the `image_pipeline` source used for image rectification next to `apriltag_ros`:

```sh
./apriltag_ros/fetch_dependencies.sh
```

The script checks out `apriltag` v3.4.5, `apriltag_msgs` 2.0.2, and the ROS 2 Humble branch of `image_pipeline`. Existing Git repositories are left unchanged, so the script can be run repeatedly without overwriting local work.

## Build from source (ROS 2 Humble)

The following commands assume that this repository is located at `src/apriltag_ros` in a ROS 2 workspace. Set `APRILTAG_WS` to the actual workspace path before running them:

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

The `--packages-up-to` option builds `apriltag`, `apriltag_msgs`, `apriltag_ros`, and the `image_proc` rectification node in dependency order. In each new terminal, set `APRILTAG_WS` again and source both `/opt/ros/humble/setup.bash` and `${APRILTAG_WS}/install/setup.bash` before using the packages.

## Topics

### Subscriptions:
The node subscribes via a `image_transport::CameraSubscriber` to rectified images on topic `image_rect`. The set of topic names depends on the type of image transport (parameter `image_transport`) selected (`raw` or `compressed`):
- `image_rect` (`raw`, type: `sensor_msgs/msg/Image`)
- `image_rect/compressed` (`compressed`, type: `sensor_msgs/msg/CompressedImage`)
- `camera_info` (type: `sensor_msgs/msg/CameraInfo`)

### Publisher:
- `/tf` (type: `tf2_msgs/msg/TFMessage`)
- `detections` (type: `apriltag_msgs/msg/AprilTagDetectionArray`)

The camera intrinsics `P` in `CameraInfo` are used to compute the marker tag pose `T` from the homography `H`. The image and the camera intrinsics need to have the same timestamp.

The tag poses are published on the standard TF topic `/tf` with the header set to the image header and `child_frame_id` set to either `tag<family>:<id>` (e.g. "tag36h11:0") or the frame name selected via configuration file. Additional information about detected tags is published as `AprilTagDetectionArray` message, which contains the original homography  matrix, the `hamming` distance and the `decision_margin` of the detection.

## Configuration

The node is configured via a yaml configurations file. For the complete ROS yaml parameter file syntax, see: https://github.com/ros2/rcl/tree/master/rcl_yaml_param_parser.

The configuration file has the format:
```yaml
apriltag:                 # node name
  ros__parameters:
    # setup (defaults)
    image_transport: raw  # image format: "raw" or "compressed"
    family: 36h11         # tag family name: 16h5, 25h9, 36h11
    size: 1.0             # default tag edge size in meter
    profile: false        # print profiling information to stdout

    # tuning of detection (defaults)
    max_hamming: 0        # maximum allowed hamming distance (corrected bits)
    detector:
      threads: 1          # number of threads
      decimate: 2.0       # decimate resolution for quad detection
      blur: 0.0           # sigma of Gaussian blur for quad detection
      refine: 1           # snap to strong gradients
      sharpening: 0.25    # sharpening of decoded images
      debug: 0            # write additional debugging images to current working directory

    pose_estimation_method: "pnp" # method for estimating the tag pose

    # (optional) list of tags
    # If defined, 'frames' and 'sizes' must have the same length as 'ids'.
    tag:
      ids:    [<id1>, <id2>, ...]         # tag IDs for which to publish transform
      frames: [<frame1>, <frame2>, ...]   # frame names
      sizes:  [<size1>, <size1>, ...]     # tag-specific edge size, overrides the default 'size'
```

The `family` (string) defines the tag family for the detector and must be one of `16h5`, `25h9`, `36h11`, `Circle21h7`, `Circle49h12`, `Custom48h12`, `Standard41h12`, `Standard52h13`. `size` (float) is the tag edge size in meters, assuming square markers.

Instead of publishing all tag poses, the list `tag.ids` can be used to only publish selected tag IDs. Each tag can have an associated child frame name in `tag.frames` and a tag specific size in `tag.sizes`. These lists must either have the same length as `tag.ids` or may be empty. In this case, a default frame name of the form `tag<family>:<id>` and the default tag edge size `size` will be used.

The remaining parameters are set to the their default values from the library. See `apriltag.h` for a more detailed description of their function.

See [tags_36h11.yaml](cfg/tags_36h11.yaml) for an example configuration that publishes specific tag poses of the 36h11 family.

## Nodes

### Standalone Executable

First start the camera driver and use `ros2 topic list` to find its rectified image and matching `CameraInfo` topics. Then launch `apriltag_node`, replacing the two example camera topics when necessary:

```sh
source /opt/ros/humble/setup.bash
source "${APRILTAG_WS}/install/setup.bash"

ros2 run apriltag_ros apriltag_node --ros-args \
    -r image_rect:=/camera/image_rect \
    -r camera_info:=/camera/camera_info \
    --params-file "$(ros2 pkg prefix apriltag_ros)/share/apriltag_ros/cfg/tags_36h11.yaml"
```

The image must be rectified, and its resolution and timestamp must match the selected `CameraInfo`. Before launching, update [tags_36h11.yaml](cfg/tags_36h11.yaml) for the printed tags:

- `family`: tag family, for example `36h11`.
- `size`: physical tag edge length in metres; this controls the TF translation scale.
- `tag.ids`: IDs to publish. Use an empty list (`[]`) to accept every detected ID.
- `tag.frames`: optional TF child-frame names; when set, its length must match `tag.ids`.
- `tag.sizes`: optional per-tag sizes; when set, its length must match `tag.ids`.
- `qos_profile`: use `sensor_data` if the camera publishes images with Best Effort reliability and the node receives no images with `default`.

Check that the node is running and inspect its output with:

```sh
ros2 node info /apriltag
ros2 topic hz /detections
ros2 topic echo /detections
ros2 run tf2_ros tf2_echo camera_color_optical_frame tag_0
```

Replace `camera_color_optical_frame` and `tag_0` with the image header frame and configured tag frame. If detections are published but no TF is available, verify that `CameraInfo` contains valid calibration values and that `pose_estimation_method` is not empty.

### Composable Node

For more efficient intraprocess communication, a composable node is provided:
```sh
$ ros2 component types
apriltag_ros
  AprilTagNode
```

This `AprilTagNode` component can be loaded with other nodes into a "container node" process where they used shared-memory communication to prevent unnecessary data copies. The example launch file [camera_36h11.launch.yml](launch/camera_36h11.launch.yml) loads the `AprilTagNode` component together with the `camera::CameraNode` component from the [`camera_ros` package](https://index.ros.org/p/camera_ros/) (`sudo apt install ros-$ROS_DISTRO-camera-ros`) into one container and enables `use_intra_process_comms` for both:
```sh
ros2 launch apriltag_ros camera_36h11.launch.yml
```
