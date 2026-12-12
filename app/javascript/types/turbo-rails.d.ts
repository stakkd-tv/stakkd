declare module '@hotwired/turbo-rails' {
  export const Turbo: {
    visit(
      location: string | URL,
      options?: { action?: 'advance' | 'replace' | 'restore'; frame?: string }
    ): void
    renderStreamMessage(message: string): void
  }
}
