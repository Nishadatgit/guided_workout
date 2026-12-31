package dev.holdfast.holdfast

import com.ryanheise.audioservice.AudioServiceActivity

// Shares its Flutter engine with the media service, so a workout outlives the
// activity.
class MainActivity : AudioServiceActivity()
