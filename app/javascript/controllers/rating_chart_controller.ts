import { Controller } from '@hotwired/stimulus'
import type { EChartsType } from 'echarts/core'

interface RatingPoint {
  number: number
  title: string
  average: number | null
  count: number
  path: string
}

export default class extends Controller<HTMLDetailsElement> {
  static targets = ['chart', 'item', 'link', 'summary']
  static values = { points: Array, bounds: Array }

  declare readonly chartTarget: HTMLElement
  declare readonly itemTarget: HTMLSelectElement
  declare readonly linkTarget: HTMLAnchorElement
  declare readonly summaryTarget: HTMLElement
  declare readonly pointsValue: RatingPoint[]
  declare readonly boundsValue: number[]

  private chart?: EChartsType
  private resizeObserver?: ResizeObserver
  private renderVersion = 0

  connect() {
    this.toggleChart()
  }

  async toggleChart() {
    if (!this.element.open) return

    if (this.chart) {
      this.chart.resize()
      return
    }

    const version = this.renderVersion
    try {
      const { init } = await import('../helpers/ratingChart')
      // Loading can finish after closing, navigating away or caching the page.
      if (
        version !== this.renderVersion ||
        !this.element.isConnected ||
        !this.element.open ||
        this.chart
      )
        return

      this.renderChart(init)
    } catch (error) {
      console.error('Unable to load rating chart', error)
    }
  }

  private renderChart(init: typeof import('echarts/core').init) {
    // A collapsed details element has no usable chart dimensions.
    const style = getComputedStyle(this.chartTarget)
    this.chart = init(this.chartTarget)
    this.chart.setOption({
      animation: false,
      grid: { top: 12, right: 12, bottom: 28, left: 30 },
      xAxis: {
        type: 'category',
        data: this.pointsValue.map((point) => point.number),
        axisLabel: { color: style.color, hideOverlap: true },
        axisLine: { lineStyle: { color: style.color, opacity: 0.2 } },
        axisTick: { show: false },
        boundaryGap: true
      },
      yAxis: {
        type: 'value',
        min: this.boundsValue[0],
        max: this.boundsValue[1],
        splitNumber: 3,
        minInterval: 1,
        axisLabel: { color: style.color },
        splitLine: { lineStyle: { color: style.color, opacity: 0.15 } }
      },
      series: [
        {
          type: 'line',
          data: this.pointsValue.map((point) => point.average),
          // Unrated items occupy their own position and must break the line.
          connectNulls: false,
          symbol: 'circle',
          symbolSize: 8,
          showAllSymbol: true,
          itemStyle: { color: style.getPropertyValue('--color-pop').trim() },
          lineStyle: { width: 2 },
          emphasis: { scale: 1.5 }
        }
      ]
    })
    this.chart.on('click', 'series', (event) => {
      this.itemTarget.value = String(event.dataIndex)
      // Keep Slim Select and the point details in sync with chart clicks.
      this.itemTarget.dispatchEvent(new Event('change', { bubbles: true }))
    })
    this.selectPoint()

    this.resizeObserver = new ResizeObserver(() => {
      if (this.element.open) this.chart?.resize()
    })
    this.resizeObserver.observe(this.chartTarget)
  }

  disconnect() {
    this.dispose()
  }

  dispose() {
    this.renderVersion++
    this.resizeObserver?.disconnect()
    this.chart?.dispose()
    this.chart = undefined
  }

  selectPoint() {
    const index = Number(this.itemTarget.value)
    const point = this.pointsValue[index]
    if (point.average === null) return

    this.linkTarget.textContent = point.title
    this.linkTarget.href = point.path
    const average = point.average.toLocaleString('en', {
      minimumFractionDigits: 1,
      maximumFractionDigits: 1
    })
    this.summaryTarget.textContent = `${average} / ${this.boundsValue[1]} · ${point.count.toLocaleString('en')} ${point.count === 1 ? 'rating' : 'ratings'}`
    this.chart?.dispatchAction({ type: 'downplay', seriesIndex: 0 })
    this.chart?.dispatchAction({
      type: 'highlight',
      seriesIndex: 0,
      dataIndex: index
    })
  }
}
