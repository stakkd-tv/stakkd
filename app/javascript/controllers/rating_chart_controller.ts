import { Controller } from '@hotwired/stimulus'
import type { DataZoomComponentOption } from 'echarts/components'
import type { EChartsType } from 'echarts/core'

interface RatingPoint {
  number: number
  title: string
  average: number | null
  count: number
  path: string
}

export default class extends Controller<HTMLDetailsElement> {
  static targets = ['chart', 'item', 'link', 'summary', 'range']
  static values = { points: Array, bounds: Array }

  declare readonly chartTarget: HTMLElement
  declare readonly itemTarget: HTMLSelectElement
  declare readonly linkTarget: HTMLAnchorElement
  declare readonly summaryTarget: HTMLElement
  declare readonly rangeTarget: HTMLOutputElement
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
      const charting = await import('../helpers/ratingChart')
      // Loading can finish after closing, navigating away or caching the page.
      if (
        version !== this.renderVersion ||
        !this.element.isConnected ||
        !this.element.open ||
        this.chart
      )
        return

      this.renderChart(charting)
    } catch (error) {
      console.error('Unable to load rating chart', error)
    }
  }

  private renderChart({
    init,
    color
  }: typeof import('../helpers/ratingChart')) {
    // A collapsed details element has no usable chart dimensions.
    const style = getComputedStyle(this.chartTarget)
    const pop = style.getPropertyValue('--color-pop').trim()
    this.chart = init(this.chartTarget)
    this.chart.setOption({
      animation: false,
      grid: { top: 12, right: 20, bottom: 100, left: 30 },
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
      dataZoom: [
        {
          type: 'slider',
          xAxisIndex: 0,
          start: 0,
          end: 100,
          bottom: 20,
          left: 30,
          right: 20,
          height: 40,
          showDataShadow: true,
          fillerColor: color.modifyAlpha(pop, 0.12),
          borderColor: color.modifyAlpha(pop, 0.3),
          selectedDataBackground: {
            lineStyle: { color: pop, opacity: 0.6 },
            areaStyle: { color: pop, opacity: 0.15 }
          },
          handleStyle: { color: pop, borderColor: pop },
          moveHandleStyle: { color: pop, opacity: 0.4 },
          emphasis: {
            handleStyle: { color: pop, borderColor: pop },
            moveHandleStyle: { color: pop, opacity: 0.7 }
          },
          textStyle: { color: style.color },
          // Exclude off-screen points so a one-item range renders only that item.
          filterMode: 'filter'
        },
        {
          type: 'inside',
          xAxisIndex: 0,
          filterMode: 'filter',
          // Leave ordinary wheel scrolling available on the page.
          zoomOnMouseWheel: 'ctrl',
          moveOnMouseMove: true,
          moveOnMouseWheel: false
        }
      ],
      series: [
        {
          type: 'line',
          data: this.pointsValue.map((point) => point.average),
          // Unrated items occupy their own position and must break the line.
          connectNulls: false,
          symbol: 'circle',
          symbolSize: 8,
          // Isolated ratings have no line segment and must remain visible between gaps.
          showAllSymbol: true,
          itemStyle: { color: pop },
          lineStyle: { width: 2 },
          emphasis: { scale: 1.5 }
        }
      ]
    })
    this.chart.on('datazoom', () => this.syncRange())
    this.chart.on('click', 'series', (event) => {
      this.itemTarget.value = String(event.dataIndex)
      // Keep Slim Select and the point details in sync with chart clicks.
      this.itemTarget.dispatchEvent(new Event('change', { bubbles: true }))
    })
    this.syncRange()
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

  private setRange(start: number, end: number) {
    this.chart?.dispatchAction({
      type: 'dataZoom',
      startValue: start,
      endValue: end
    })
  }

  private get visibleRange() {
    if (!this.chart) return { start: 0, end: this.pointsValue.length - 1 }

    const zoom = (
      this.chart.getOption().dataZoom as DataZoomComponentOption[]
    )[0]
    return { start: Number(zoom.startValue), end: Number(zoom.endValue) }
  }

  private syncRange() {
    const { start, end } = this.visibleRange
    const first = this.pointsValue[start].number
    const last = this.pointsValue[end].number
    this.rangeTarget.textContent = `${first} – ${last}`
  }

  selectPoint() {
    const index = Number(this.itemTarget.value)
    const point = this.pointsValue[index]
    if (point.average === null) return

    // The selector includes every rated item, even outside the current window.
    const { start, end } = this.visibleRange
    if (index < start || index > end) {
      const width = end - start
      const nextStart = Math.max(
        0,
        Math.min(index, this.pointsValue.length - 1 - width)
      )
      this.setRange(nextStart, nextStart + width)
    }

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
