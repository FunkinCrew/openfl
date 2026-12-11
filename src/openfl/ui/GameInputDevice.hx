package openfl.ui;

import lime.ui.Gamepad;
import lime.system.PowerInfo;
import openfl.utils.ByteArray;

@:access(openfl.ui.GameInputControl)
@:final class GameInputDevice
{
	/**
		Specifies the maximum size for the buffer used to cache sampled control values.
		If `startCachingSamples` returns samples that require more memory than you specify,
		it throws a memory error.
	**/
	public static inline var MAX_BUFFER_SIZE:Int = 32000;

	/**
		Enables or disables this device.
	**/
	public var enabled:Bool;

	/**
		Returns the ID of this device.
	**/
	public var id(default, null):String;

	/**
		Returns the name of this device.
	**/
	public var name(default, null):String;

	/**
		Returns the number of controls on this device.
	**/
	public var numControls(get, never):Int;

	/**
		Specifies the rate (in milliseconds) at which to retrieve control values.
	**/
	public var sampleInterval:Int;

	@:noCompletion private var __axis:Map<Int, GameInputControl> = new Map();
	@:noCompletion private var __button:Map<Int, GameInputControl> = new Map();
	@:noCompletion private var __controls:Array<GameInputControl> = new Array();
	@:noCompletion private var __gamepad:Gamepad;

	@:noCompletion private function new(gamepad:Gamepad)
	{
		this.__gamepad = gamepad;
		this.id = gamepad.guid;
		this.name = gamepad.name;

		var control:GameInputControl;

		for (i in 0...6)
		{
			control = new GameInputControl(this, "AXIS_" + i, -1, 1);
			__axis.set(i, control);
			__controls.push(control);
		}

		for (i in 0...15)
		{
			control = new GameInputControl(this, "BUTTON_" + i, 0, 1);
			__button.set(i, control);
			__controls.push(control);
		}
	}

	/**
		Writes cached sample values to the ByteArray.
		@param	data
		@param	append
		@return
	**/
	public function getCachedSamples(data:ByteArray, append:Bool = false):Int
	{
		return 0;
	}

	public function getLimeGamepad():Gamepad
	{
		return __gamepad;
	}

	/**
		Retrieves a specific control from a device.
		@param	i
		@return
	**/
	public function getControlAt(i:Int):GameInputControl
	{
		if (i >= 0 && i < __controls.length)
		{
			return __controls[i];
		}

		return null;
	}

	/**
		Requests this device to start keeping a cache of sampled values.
		@param	numSamples
		@param	controls
	**/
	public function startCachingSamples(numSamples:Int, controls:Vector<String>):Void {}

	/**
		Stops sample caching.
	**/
	public function stopCachingSamples():Void {}

	/**
		Retrives the power info.
	**/
	public function getPowerInfo():PowerInfo
	{
		return __gamepad != null ? __gamepad.getPowerInfo() : null;
	}

	/**
		Returns whether the gamepad supports rumble.
	**/
	public function hasRumble():Bool
	{
		return __gamepad != null && __gamepad.hasRumble();
	}

	/**
		Start a rumble effect.
	**/
	public function rumble(lowFrequency:Float, highFrequency:Float, duration:Int):Bool
	{
		return __gamepad != null && __gamepad.rumble(lowFrequency, highFrequency, duration);
	}

	/**
		Returns whether the gamepad supports trigger rumble.
	**/
	public function hasRumbleTriggers():Bool
	{
		return __gamepad != null && __gamepad.hasRumbleTriggers();
	}

	/**
		Start a trigger rumble effect.
	**/
	public function rumbleTriggers(lowFrequency:Float, highFrequency:Float, duration:Int):Bool
	{
		return __gamepad != null && __gamepad.rumbleTriggers(lowFrequency, highFrequency, duration);
	}

	/**
		Returns whether the gamepad has an LED that has adjustable color.
	**/
	public function hasRGBLED():Bool
	{
		return __gamepad != null && __gamepad.hasRGBLED();
	}

	/**
		Returns whether the gamepad has an LED that has adjustable brightness.
	**/
	public function hasMonoLED():Bool
	{
		return __gamepad != null && __gamepad.hasMonoLED();
	}

	/**
		Update the LED color or brightness.
	**/
	public function setLED(red:Int, green:Int, blue:Int):Bool
	{
		return __gamepad != null && __gamepad.setLED(red, green, blue);
	}

	// Get & Set Methods
	@:noCompletion private function get_numControls():Int
	{
		return __controls.length;
	}
}
