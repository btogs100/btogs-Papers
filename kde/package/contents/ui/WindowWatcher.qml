import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    id: watcher
    property bool covered: false

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        filterByActivity: true
        virtualDesktop: desktops.currentDesktop
        activity: activities.currentActivity
        onCountChanged: watcher.check()
        onDataChanged: watcher.check()
        onActiveTaskChanged: watcher.check()
    }

    function check() {
        var c = false;
        for (var i = 0; i < tasks.count; i++) {
            var idx = tasks.index(i, 0);
            if (tasks.data(idx, TaskManager.AbstractTasksModel.IsMinimized)) continue;
            if (tasks.data(idx, TaskManager.AbstractTasksModel.IsFullScreen)
                || tasks.data(idx, TaskManager.AbstractTasksModel.IsMaximized)) { c = true; break; }
        }
        covered = c;
    }
    Timer { interval: 3000; repeat: true; running: true; onTriggered: watcher.check() }
    Component.onCompleted: check()
}
