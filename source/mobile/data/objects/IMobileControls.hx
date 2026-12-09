package mobile.data.objects;

import mobile.data.backend.MobileData;
import flixel.util.FlxSignal.FlxTypedSignal;

@:access(mobile.data.backend.MobileData)
interface IMobileControls
{
	if (MobileData.mode != 4) {
		public var buttonLeft:TouchButton;
		public var buttonUp:TouchButton;
		public var buttonRight:TouchButton;
		public var buttonDown:TouchButton;
	}
	
	public var buttonExtra:TouchButton;
	public var buttonExtra2:TouchButton;
	
	public var instance:MobileInputManager;
	public var onButtonDown:FlxTypedSignal<TouchButton->Void>;
	public var onButtonUp:FlxTypedSignal<TouchButton->Void>;
}
