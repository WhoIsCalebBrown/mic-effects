import QtQuick
import QtTest
import '../plugin' as Plugin
TestCase {
  name: 'LabUI'
  when: windowShown
  visible: true
  width: 340; height: 560
  Component { id: unit; Plugin.MicLab { width: 312 } }
  function test_inventory_and_errors() {
    let lab = createTemporaryObject(unit, this)
    lab.expanded = true
    let button = findChild(lab, 'analyzeSet')
    verify(button !== null && !button.enabled)
    let job = findChild(lab, 'labJob')
    function finish(data) {
      job.stdout.read(JSON.stringify(data))
      job.running = false
      job.exited(0)
    }
    finish({ready:[], invalid:{}})
    verify(lab.guidance.includes('Room noise'))
    lab.refresh()
    finish({ready:lab.steps, invalid:{}})
    verify(button.enabled)
    button.clicked()
    job.stderr.read('Normal voice is clipped. Record it again.')
    job.running = false
    job.exited(1)
    verify(lab.message.includes('Normal voice is clipped'))
    verify(!lab.message.includes('command failed'))
    lab.refresh()
    finish({ready:['Room noise'], invalid:{'Quiet voice':'Too quiet'}})
    verify(!button.enabled)
    verify(lab.guidance.includes('Quiet voice'))
  }
}
