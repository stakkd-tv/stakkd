import { Controller } from '@hotwired/stimulus'

export default class extends Controller<HTMLElement> {
  static targets = ['sidebar', 'toggle', 'theme']

  declare readonly sidebarTarget: HTMLElement
  declare readonly toggleTarget: HTMLButtonElement
  declare readonly themeTargets: HTMLButtonElement[]

  private mobile = window.matchMedia('(width < 48rem)')
  private darkMode = window.matchMedia('(prefers-color-scheme: dark)')

  connect() {
    this.updateSidebar()
    this.updateTheme()
    this.mobile.addEventListener('change', this.updateSidebar)
    this.darkMode.addEventListener('change', this.updateTheme)
  }

  disconnect() {
    this.mobile.removeEventListener('change', this.updateSidebar)
    this.darkMode.removeEventListener('change', this.updateTheme)
  }

  toggleSidebar() {
    if (this.mobile.matches) return

    const collapsed = document.documentElement.toggleAttribute(
      'data-admin-sidebar-collapsed'
    )
    localStorage.setItem('admin.sidebarCollapsed', String(collapsed))
    this.updateToggle()
  }

  updateToggle() {
    const expanded = this.mobile.matches
      ? this.sidebarTarget.matches(':popover-open')
      : !document.documentElement.hasAttribute('data-admin-sidebar-collapsed')
    this.toggleTarget.setAttribute('aria-expanded', String(expanded))
  }

  selectTheme(event: Event) {
    const button = event.currentTarget as HTMLButtonElement
    localStorage.setItem('admin.theme', button.value)
    this.updateTheme()
  }

  private updateSidebar = () => {
    this.sidebarTarget.popover = this.mobile.matches ? 'auto' : null
    this.updateToggle()
  }

  private updateTheme = () => {
    const saved = localStorage.getItem('admin.theme')
    const theme =
      saved === 'light' || saved === 'dark'
        ? saved
        : this.darkMode.matches
          ? 'dark'
          : 'light'
    document.documentElement.style.colorScheme = theme
    for (const button of this.themeTargets) {
      button.setAttribute('aria-pressed', String(button.value === theme))
    }
  }
}
