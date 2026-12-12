import type { TokenizerAndRendererExtension } from 'marked'
import inlineSpoilers from 'marked-inline-spoilers'

// The package declares the return value as Marked's top-level options type.
const spoilerExtension = inlineSpoilers() as TokenizerAndRendererExtension

export const MARKED_CONFIG = { extensions: [spoilerExtension] }
