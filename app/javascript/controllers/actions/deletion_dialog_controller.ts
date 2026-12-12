/// <reference path="../../types/turbo-rails.d.ts" />

import { Turbo } from '@hotwired/turbo-rails'
import { csrfToken } from '../../helpers/csrfToken'
import DialogController from '../dialog_controller'

// Connects to data-controller="deletion-dialog"
export default class extends DialogController {
  static targets = ['confirmation']

  declare confirmationTarget: HTMLElement

  // URL values
  declare deleteRecordUrl: string
  private turboStream = false

  connect() {
    super.connect()

    this.deleteRecordUrl = ''
  }

  setVariables(detail: {
    button: HTMLButtonElement
    deleteRecordUrl: string
    confirmation?: string
    turboStream?: boolean
  }): void {
    this.deleteRecordUrl = detail.deleteRecordUrl
    this.turboStream = detail.turboStream ?? false
    this.confirmationTarget.textContent =
      detail.confirmation || 'This action cannot be undone.'
  }

  resetVariables() {
    this.deleteRecordUrl = ''
    this.turboStream = false
  }

  async submit() {
    const url = this.deleteRecordUrl
    if (!url) {
      return
    }

    const response = await this._sendRequest(url, 'DELETE', null)

    if (!response.ok) {
      // TODO: Alert the user that it could not be added to history
      console.error(response.status)
      return
    }

    if (
      response.headers
        .get('Content-Type')
        ?.startsWith('text/vnd.turbo-stream.html')
    ) {
      Turbo.renderStreamMessage(await response.text())
    }

    this._broadcastUpdates()

    this.close()
  }

  async _sendRequest(
    url: string,
    method: string,
    body: BodyInit | null | undefined
  ) {
    return fetch(url, {
      method,
      body,
      headers: {
        Accept: this.turboStream
          ? 'text/vnd.turbo-stream.html'
          : 'application/json',
        'X-CSRF-Token': csrfToken()
      }
    })
  }

  _broadcastUpdates() {
    this.dispatch('deleted', {
      target: window,
      detail: {
        target: this.triggeredBy
      }
    })
  }
}
