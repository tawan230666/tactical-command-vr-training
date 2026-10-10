import { HeartRate } from '@zos/sensor'
import { localStorage } from '@zos/storage'

const heartRate = new HeartRate()

const onHeartRate = () => {
  const value = heartRate.getCurrent()
  if (value > 0) {
    localStorage.setItem('latest_heart_rate', value)
    localStorage.setItem('latest_heart_rate_at', Date.now())
  }
}

AppService({
  onInit() {
    localStorage.setItem('service_running', true)
    heartRate.onCurrentChange(onHeartRate)
  },

  onDestroy() {
    heartRate.offCurrentChange(onHeartRate)
    localStorage.setItem('service_running', false)
  },
})
