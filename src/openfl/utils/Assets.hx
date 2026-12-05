package openfl.utils;

import haxe.io.Path;
import lime.app.Promise;
import lime.media.AudioBuffer;
import lime.utils.AssetLibrary as LimeAssetLibrary;
import lime.utils.Assets as LimeAssets;
import lime.utils.Log;
import openfl.Lib;
import openfl.display.BitmapData;
import openfl.display.MovieClip;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.media.Sound;
import openfl.text.Font;

/**
	The Assets class provides a cross-platform interface to access
	embedded images, fonts, sounds and other resource files.

	The contents are populated automatically when an application
	is compiled using the OpenFL command-line tools, based on the
	contents of the *.xml project file.

	For most platforms, the assets are included in the same directory
	or package as the application, and the paths are handled
	automatically. For web content, the assets are preloaded before
	the start of the rest of the application. You can customize the
	preloader by extending the `NMEPreloader` class,
	and specifying a custom preloader using <window preloader="" />
	in the project file.

	@see [Working with bitmap assets](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/working-with-bitmap-assets.html)
	@see [Working with byte array assets](https://books.openfl.org/openfl-developers-guide/working-with-byte-arrays/working-with-byte-array-assets.html)
	@see [Working with font assets](https://books.openfl.org/openfl-developers-guide/using-the-textfield-class/working-with-font-assets.html)
	@see [Working with sound assets](https://books.openfl.org/openfl-developers-guide/working-with-sound/working-with-sound-assets.html)
**/
@:access(openfl.display.BitmapData)
@:access(openfl.display.Sprite)
@:access(openfl.events.Event)
@:access(openfl.media.Sound)
@:access(openfl.text.Font)
@:access(openfl.utils.AssetLibrary)
class Assets
{
	public static var allowCompressedTextures:Bool = true;

	public static var allowHardwareTextures:Bool = true;

	public static var cache:IAssetCache = new AssetCache();

	@:noCompletion private static var dispatcher:EventDispatcher #if !macro = new EventDispatcher() #end;
	@:noCompletion private static var libraryBindings:Map<String, AssetLibrary> = new Map();

	public static function addEventListener(type:String, listener:Dynamic, useCapture:Bool = false, priority:Int = 0, useWeakReference:Bool = false):Void
	{
		if (!LimeAssets.onChange.has(LimeAssets_onChange))
		{
			LimeAssets.onChange.add(LimeAssets_onChange);
		}

		dispatcher.addEventListener(type, listener, useCapture, priority, useWeakReference);
	}

	public static function dispatchEvent(event:Event):Bool
	{
		return dispatcher.dispatchEvent(event);
	}

	/**
		Returns whether a specific asset exists
		@param	id 		The ID or asset path for the asset
		@param	type	The asset type to match, or null to match any type
		@param	allowCompressedTextures Whether to check for compressed texture formats (e.g., ASTC) when the asset is a PNG. Defaults to true.
		@return		Whether the requested asset ID and type exists
	**/
	public static function exists(id:String, type:AssetType = null, allowCompressedTextures:Bool = true):Bool
	{
		if (allowCompressedTextures && Assets.allowCompressedTextures)
		{
			if (id != null && Path.extension(id) == "png")
			{
				if (LimeAssets.exists(Path.withExtension(id, "astc"), BINARY) || LimeAssets.exists(Path.withExtension(id, "dds"), BINARY))
				{
					return true;
				}
			}
			else if (id != null && (Path.extension(id) == "astc" || Path.extension(id) == "dds") && type != AssetType.BINARY)
			{
				type = AssetType.BINARY;
			}
		}

		return LimeAssets.exists(id, cast type);
	}

	/**
		Gets an instance of an embedded bitmap.

		```haxe
		var bitmap = new Bitmap (Assets.getBitmapData ("image.png"));
		```

		_Note:_ This method may behave differently, depending on the target
		platform. On targets that can quickly create new BitmapData instances
		synchronously, every call to `Assets.getBitmapData()` with the same ID
		will return a BitmapData instance with its own separate copy of the
		underlying image data. However, on other targets where loading
		BitmapData synchronously is unacceptably slow, or where BitmapData may
		not be loaded synchronously at all (meaning that there is no choice but
		to load it asynchronously), every call to `Assets.getBitmapData()` with
		the same ID may return a BitmapData instance that shares the same
		underlying image data each time.

		With that in mind, modifying or disposing the contents of the BitmapData
		returned by `Assets.getBitmapData()` may affect the results of future
		calls to `Assets.getBitmapData()` on some targets. To access a
		BitmapData instance that may be modified or disposed without affecting
		future calls to `Assets.getBitmapData()`, call the BitmapData instance's
		`clone()` method to manually create a copy.

		@param	id		The ID or asset path for the bitmap
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@param  allowCompressedTextures		(Optional) Wether to allow compressed textures to be used to get this bitmap (Default: true)
		@param	allowHardwareTextures		(Optional) Wether to allow hardware textures to be used (Default: true)
		We wont load graphic to GPU, if it Compressed.
		@return		A new BitmapData object

		@see [Working with bitmap assets](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/working-with-bitmap-assets.html)
	**/
	public static function getBitmapData(id:String, useCache:Bool = true, allowCompressedTextures:Bool = true, allowHardwareTextures:Bool = true):BitmapData
	{
		if (useCache && cache.enabled && cache.hasBitmapData(id))
		{
			var bitmapData = cache.getBitmapData(id);

			if (isValidBitmapData(bitmapData))
			{
				return bitmapData;
			}
		}

		if (allowCompressedTextures && Assets.allowCompressedTextures)
		{
			final textureID:String = Path.withExtension(id, "astc");

			if (LimeAssets.exists(textureID, BINARY))
			{
				if (Lib.current.stage.context3D.isASTCSupported())
				{
					var bitmapData = BitmapData.fromTexture(Lib.current.stage.context3D.createASTCTexture(LimeAssets.getBytes(textureID)), false);

					if (useCache && cache.enabled)
					{
						cache.setBitmapData(id, bitmapData);
					}

					return bitmapData;
				}
				else if (Path.extension(id) == "astc")
				{
					Log.error("ASTC is not supported");

					return null;
				}
			}
			else if (Path.extension(id) == "astc")
			{
				Log.error("There is no " + AssetType.BINARY + " asset with an ID of \"" + textureID + "\"");

				return null;
			}

			final textureID:String = Path.withExtension(id, "dds");

			if (LimeAssets.exists(textureID, BINARY))
			{
				if (Lib.current.stage.context3D.isS3TCSupported())
				{
					var bitmapData = BitmapData.fromTexture(Lib.current.stage.context3D.createS3TCTexture(LimeAssets.getBytes(textureID)), false);

					if (useCache && cache.enabled)
					{
						cache.setBitmapData(id, bitmapData);
					}

					return bitmapData;
				}
				else if (Path.extension(id) == "dds")
				{
					Log.error("S3TC is not supported");

					return null;
				}
			}
			else if (Path.extension(id) == "dds")
			{
				Log.error("There is no " + AssetType.BINARY + " asset with an ID of \"" + textureID + "\"");

				return null;
			}
		}

		var image = LimeAssets.getImage(id, false);

		if (image != null)
		{
			var hardware = (allowHardwareTextures && Assets.allowHardwareTextures);

			var bitmapData = BitmapData.fromImage(image, true, hardware);

			bitmapData.getTexture(Lib.current.stage.context3D);

			bitmapData.__asset = true;

			if (useCache && cache.enabled)
			{
				cache.setBitmapData(id, bitmapData);
			}

			return bitmapData;
		}

		return null;
	}

	/**
		Gets an instance of an embedded binary asset

		```haxe
		var bytes = Assets.getBytes ("file.zip");
		```

		@param	id		The ID or asset path for the asset
		@return		A new ByteArray object

		@see [Working with byte array assets](https://books.openfl.org/openfl-developers-guide/working-with-byte-arrays/working-with-byte-array-assets.html)
	**/
	public static function getBytes(id:String):ByteArray
	{
		return LimeAssets.getBytes(id);
	}

	/**
		Gets an instance of an embedded font

		```haxe
		var fontName = Assets.getFont ("font.ttf").fontName;
		```

		@param	id		The ID or asset path for the font
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return		A new Font object

		@see [Working with font assets](https://books.openfl.org/openfl-developers-guide/using-the-textfield-class/working-with-font-assets.html)
	**/
	public static function getFont(id:String, useCache:Bool = true):Font
	{
		if (useCache && cache.enabled && cache.hasFont(id))
		{
			return cache.getFont(id);
		}

		var limeFont = LimeAssets.getFont(id, false);

		if (limeFont != null)
		{
			var font = new Font();

			font.__fromLimeFont(limeFont);

			if (useCache && cache.enabled)
			{
				cache.setFont(id, font);
			}

			return font;
		}

		return new Font();
	}

	public static function getLibrary(name:String):LimeAssetLibrary
	{
		return LimeAssets.getLibrary(name);
	}

	/**
		Gets an instance of an included MovieClip

		```haxe
		var movieClip = Assets.getMovieClip ("library:BouncingBall");
		```

		@param	id		The ID for the MovieClip
		@return		A new MovieClip object
	**/
	public static function getMovieClip(id:String):MovieClip
	{
		var libraryName = id.substring(0, id.indexOf(":"));
		var symbolName = id.substr(id.indexOf(":") + 1);
		var limeLibrary = getLibrary(libraryName);

		if (limeLibrary != null)
		{
			if ((limeLibrary is AssetLibrary))
			{
				var library:AssetLibrary = cast limeLibrary;

				if (library.exists(symbolName, cast AssetType.MOVIE_CLIP))
				{
					if (library.isLocal(symbolName, cast AssetType.MOVIE_CLIP))
					{
						return library.getMovieClip(symbolName);
					}
					else
					{
						Log.error("MovieClip asset \"" + id + "\" exists, but only asynchronously");
						return null;
					}
				}
			}

			Log.error("There is no MovieClip asset with an ID of \"" + id + "\"");
		}
		else
		{
			Log.error("There is no asset library named \"" + libraryName + "\"");
		}

		return null;
	}

	/**
		Gets the file path (if available) for an asset

		```haxe
		var path = Assets.getPath ("file.txt");
		```

		@param	id		The ID or asset path for the asset
		@return		The path to the asset, or null if it does not exist
	**/
	public static function getPath(id:String):String
	{
		return LimeAssets.getPath(id);
	}

	/**
		Gets an instance of an embedded sound

		```haxe
		var sound = Assets.getSound ("sound.wav");
		```

		@param	id		The ID or asset path for the sound
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return		A new Sound object

		@see [Working with sound assets](https://books.openfl.org/openfl-developers-guide/working-with-sound/working-with-sound-assets.html)
	**/
	public static function getSound(id:String, useCache:Bool = true):Sound
	{
		if (useCache && cache.enabled && cache.hasSound(id))
		{
			var sound = cache.getSound(id);

			if (isValidSound(sound))
			{
				return sound;
			}
		}

		var buffer = LimeAssets.getAudioBuffer(id, false);

		if (buffer != null)
		{
			var sound = Sound.fromAudioBuffer(buffer);

			if (useCache && cache.enabled)
			{
				cache.setSound(id, sound);
			}

			return sound;
		}

		return null;
	}

	/**
		Gets an instance of an embedded music asset

		```haxe
		var music = Assets.getMusic ("music.ogg");
		```

		@param	id		The ID or asset path for the music
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true). Only applies when falling back to `getSound()`
		@return		A new Sound object, or null if the music could not be loaded

		@see [Working with sound assets](https://books.openfl.org/openfl-developers-guide/working-with-sound/working-with-sound-assets.html)
	**/
	public static function getMusic(id:String, useCache:Bool = true):Sound
	{
		#if lime_miniaudio
		var buffer = AudioBuffer.fromBytes(LimeAssets.getBytes(id), true);

		if (buffer != null)
		{
			return Sound.fromAudioBuffer(buffer);
		}

		return null;
		#else
		return getSound(id, useCache);
		#end
	}

	/**
		Gets an instance of an embedded text asset

		```haxe
		var text = Assets.getText ("text.txt");
		```

		@param	id		The ID or asset path for the asset
		@return		A new String object
	**/
	public static function getText(id:String):String
	{
		return LimeAssets.getText(id);
	}

	public static function hasEventListener(type:String):Bool
	{
		return dispatcher.hasEventListener(type);
	}

	public static function hasLibrary(name:String):Bool
	{
		return LimeAssets.hasLibrary(name);
	}

	/**
		Connects a user-defined class to a related asset class.

		This method call is added to the beginning of user-defined class constructors when
		the `@:bind` meta-data is used. This allows insertion of related asset resources in
		compatible super classes, such as `openfl.display.MovieClip`.
		@param	className 		The registered class name of the asset constructor
		@param  instance		The current class instance to be bound (default is null)
		@return		Whether asset binding was successful
	**/
	public static function initBinding(className:String, instance:Dynamic = null):Void
	{
		if (libraryBindings.exists(className))
		{
			var library = libraryBindings.get(className);

			if (instance == null)
			{
				Sprite.__constructor = function(instance:Sprite)
				{
					instance.__bind(library, className);
				}
			}
			else
			{
				Sprite.__constructor = null;
				instance.__bind(library, className);
			}
		}
		else
		{
			Log.warn("No asset is registered as \"" + className + "\"");
		}
	}

	/**
		Returns whether an asset is "local", and therefore can be loaded synchronously
		@param	id 		The ID or asset path for the asset
		@param	type	The asset type to match, or null to match any type
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return	Whether the asset is local
	**/
	public static function isLocal(id:String, type:AssetType = null, useCache:Bool = true):Bool
	{
		if (useCache && cache.enabled)
		{
			if (type == AssetType.IMAGE || type == null)
			{
				if (cache.hasBitmapData(id)) return true;
			}

			if (type == AssetType.FONT || type == null)
			{
				if (cache.hasFont(id)) return true;
			}

			if (type == AssetType.SOUND || type == AssetType.MUSIC || type == null)
			{
				if (cache.hasSound(id)) return true;
			}
		}

		var libraryName = id.substring(0, id.indexOf(":"));
		var symbolName = id.substr(id.indexOf(":") + 1);
		var library = getLibrary(libraryName);

		if (library != null)
		{
			return library.isLocal(symbolName, cast type);
		}

		return false;
	}

	@:analyzer(ignore) private static function isValidBitmapData(bitmapData:BitmapData):Bool
	{
		return (bitmapData != null && (bitmapData.image != null || bitmapData.__texture != null));
	}

	@:noCompletion private static function isValidSound(sound:Sound):Bool
	{
		@:privateAccess
		return (sound != null && LimeAssets.isValidAudio(sound.__buffer));
	}

	/**
		Returns a list of all embedded assets (by type)
		@param	type	The asset type to match, or null to match any type
		@return	An array of asset ID values
	**/
	public static function list(type:AssetType = null):Array<String>
	{
		return LimeAssets.list(cast type);
	}

	/**
		Loads an included bitmap asset asynchronously

		```haxe
		Assets.loadBitmapData ("image.png").onComplete (handleImage);
		```

		@param	id 		The ID or asset path for the asset
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@param  allowCompressedTextures		(Optional) Wether to allow compressed textures to be used to get this bitmap (Default: true)
		@param	allowHardwareTextures		(Optional) Wether to allow hardware textures to be used (Default: true)
		@return		Returns a Future<BitmapData>

		@see [Working with bitmap assets](https://books.openfl.org/openfl-developers-guide/working-with-bitmaps/working-with-bitmap-assets.html)
	**/
	public static function loadBitmapData(id:String, useCache:Null<Bool> = true, allowCompressedTextures:Bool = true,
			allowHardwareTextures:Bool = true):Future<BitmapData>
	{
		if (useCache == null) useCache = true;

		var promise = new Promise<BitmapData>();

		if (useCache && cache.enabled && cache.hasBitmapData(id))
		{
			var bitmapData = cache.getBitmapData(id);

			if (isValidBitmapData(bitmapData))
			{
				promise.complete(bitmapData);
				return promise.future;
			}
		}

		if (allowCompressedTextures && Assets.allowCompressedTextures)
		{
			final textureID:String = Path.withExtension(id, "astc");

			if (LimeAssets.exists(textureID, BINARY))
			{
				if (Lib.current.stage.context3D.isASTCSupported())
				{
					#if lime_bgfx
					var work = Future.ofWork(function():BitmapData
					{
						var bytes = LimeAssets.getBytes(textureID);

						var texture = Lib.current.stage.context3D.createASTCTexture(bytes);

						return BitmapData.fromTexture(texture, false);
					});

					work.onComplete(function(bitmapData:BitmapData):Void
					{
						if (bitmapData != null)
						{
							if (useCache && cache.enabled)
							{
								cache.setBitmapData(id, bitmapData);
							}

							promise.complete(bitmapData);
						}
						else
						{
							promise.error("[Assets] Could not load Image \"" + textureID + "\"");
						}
					});

					work.onError(promise.error);

					work.onProgress(promise.progress);
					#else
					var future = LimeAssets.loadBytes(textureID);

					future.onComplete(function(bytes)
					{
						if (bytes != null)
						{
							var bitmapData = BitmapData.fromTexture(Lib.current.stage.context3D.createASTCTexture(bytes), false);

							if (useCache && cache.enabled)
							{
								cache.setBitmapData(id, bitmapData);
							}

							promise.complete(bitmapData);
						}
						else
						{
							promise.error("[Assets] Could not load Image \"" + textureID + "\"");
						}
					});

					future.onError(promise.error);

					future.onProgress(promise.progress);
					#end

					return promise.future;
				}
				else if (Path.extension(id) == "astc")
				{
					return cast Future.withError("ASTC is not supported");
				}
			}
			else if (Path.extension(id) == "astc")
			{
				return cast Future.withError("There is no " + AssetType.BINARY + " asset with an ID of \"" + textureID + "\"");
			}

			final textureID:String = Path.withExtension(id, "dds");

			if (LimeAssets.exists(textureID, BINARY))
			{
				if (Lib.current.stage.context3D.isS3TCSupported())
				{
					#if lime_bgfx
					var work = Future.ofWork(function():BitmapData
					{
						var bytes = LimeAssets.getBytes(textureID);

						var texture = Lib.current.stage.context3D.createS3TCTexture(bytes);

						return BitmapData.fromTexture(texture, false);
					});

					work.onComplete(function(bitmapData:BitmapData):Void
					{
						if (bitmapData != null)
						{
							if (useCache && cache.enabled)
							{
								cache.setBitmapData(id, bitmapData);
							}

							promise.complete(bitmapData);
						}
						else
						{
							promise.error("[Assets] Could not load Image \"" + textureID + "\"");
						}
					});

					work.onError(promise.error);

					work.onProgress(promise.progress);
					#else
					var future = LimeAssets.loadBytes(textureID);

					future.onComplete(function(bytes)
					{
						if (bytes != null)
						{
							var bitmapData = BitmapData.fromTexture(Lib.current.stage.context3D.createS3TCTexture(bytes), false);

							if (useCache && cache.enabled)
							{
								cache.setBitmapData(id, bitmapData);
							}

							promise.complete(bitmapData);
						}
						else
						{
							promise.error("[Assets] Could not load Image \"" + textureID + "\"");
						}
					});

					future.onError(promise.error);

					future.onProgress(promise.progress);
					#end

					return promise.future;
				}
				else if (Path.extension(id) == "dds")
				{
					return cast Future.withError("S3TC is not supported");
				}
			}
			else if (Path.extension(id) == "dds")
			{
				return cast Future.withError("There is no " + AssetType.BINARY + " asset with an ID of \"" + textureID + "\"");
			}
		}

		#if (js && html5)
		var future = LimeAssets.loadImage(id, false);

		future.onComplete(function(image)
		{
			if (image != null)
			{
				var hardware = (allowHardwareTextures && Assets.allowHardwareTextures);

				var bitmapData = BitmapData.fromImage(image, true, hardware);

				bitmapData.getTexture(Lib.current.stage.context3D);

				bitmapData.__asset = true;

				if (useCache && cache.enabled)
				{
					cache.setBitmapData(id, bitmapData);
				}

				promise.complete(bitmapData);
			}
			else
			{
				promise.error("[Assets] Could not load Image \"" + id + "\"");
			}
		});

		future.onError(promise.error);

		future.onProgress(promise.progress);
		#else
		var work = Future.ofWork(function():BitmapData
		{
			var image = LimeAssets.getImage(id, false);

			if (image != null)
			{
				var hardware = (allowHardwareTextures && Assets.allowHardwareTextures);

				var bitmapData = BitmapData.fromImage(image, true, hardware);

				#if lime_bgfx
				bitmapData.getTexture(Lib.current.stage.context3D);
				#end

				bitmapData.__asset = true;

				return bitmapData;
			}

			return null;
		});

		work.onComplete(function(bitmapData:BitmapData):Void
		{
			if (bitmapData != null)
			{
				if (useCache && cache.enabled)
				{
					cache.setBitmapData(id, bitmapData);
				}

				promise.complete(bitmapData);
			}
			else
			{
				promise.error("[Assets] Could not load Image \"" + id + "\"");
			}
		});

		work.onError(promise.error);

		work.onProgress(promise.progress);
		#end

		return promise.future;
	}

	/**
		Loads an included byte asset asynchronously

		```haxe
		Assets.loadBytes ("file.zip").onComplete (handleBytes);
		```

		@param	id 		The ID or asset path for the asset
		@return		Returns a Future<ByteArray>

		@see [Working with byte array assets](https://books.openfl.org/openfl-developers-guide/working-with-byte-arrays/working-with-byte-array-assets.html)
	**/
	public static function loadBytes(id:String):Future<ByteArray>
	{
		var promise = new Promise<ByteArray>();

		var future = LimeAssets.loadBytes(id);

		future.onComplete(function(bytes) promise.complete(bytes));

		future.onProgress(promise.progress);

		future.onError(promise.error);

		return promise.future;
	}

	/**
		Loads an included font asset asynchronously

		```haxe
		Assets.loadFont ("font.ttf").onComplete (handleFont);
		```

		@param	id 		The ID or asset path for the asset
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return		Returns a Future<Font>

		@see [Working with font assets](https://books.openfl.org/openfl-developers-guide/using-the-textfield-class/working-with-font-assets.html)
	**/
	public static function loadFont(id:String, useCache:Null<Bool> = true):Future<Font>
	{
		if (useCache == null) useCache = true;

		var promise = new Promise<Font>();

		if (useCache && cache.enabled && cache.hasFont(id))
		{
			promise.complete(cache.getFont(id));
			return promise.future;
		}

		#if (js && html5)
		var future = LimeAssets.loadFont(id, false);

		future.onComplete(function(limeFont)
		{
			var font = new Font();

			font.__fromLimeFont(limeFont);

			if (useCache && cache.enabled)
			{
				cache.setFont(id, font);
			}

			promise.complete(font);
		});

		future.onError(promise.error);

		future.onProgress(promise.progress);
		#else
		var work = Future.ofWork(function():Font
		{
			var limeFont = LimeAssets.getFont(id, false);

			if (limeFont != null)
			{
				var font = new Font();

				font.__fromLimeFont(limeFont);

				return font;
			}

			return new Font();
		});

		work.onComplete(function(font:Font):Void
		{
			if (useCache && cache.enabled)
			{
				cache.setFont(id, font);
			}

			promise.complete(font);
		});

		work.onError(promise.error);

		work.onProgress(promise.progress);
		#end

		return promise.future;
	}

	/**
		Load an included AssetLibrary
		@param	name		The name of the AssetLibrary to load
		@return		Returns a Future<AssetLibrary>
	**/
	public static function loadLibrary(name:String):#if java Future<LimeAssetLibrary> #else Future<AssetLibrary> #end
	{
		return LimeAssets.loadLibrary(name).then(function(library)
		{
			var _library:AssetLibrary = null;

			if (library != null)
			{
				if ((library is AssetLibrary))
				{
					_library = cast library;
				}
				else
				{
					// TODO: after Lime 8.2.0 is released, use conditional
					// compilation to call LimeAssets.removeLibrary(name, false)
					// since that is a new public API
					@:privateAccess LimeAssets.libraries.remove(name);
					_library = new AssetLibrary();
					_library.__proxy = library;

					// ERIC: Figure out what bug the change here was made to fix
					// https://github.com/FunkinCrew/openfl/commit/7af97e4baff7371eba1f79959909ffca7971902e
					// https://github.com/FunkinCrew/lime/commit/f195121ebec688b417e38ab115185c8d93c349d3
					LimeAssets.registerLibrary(name, _library);
				}
			}

			return Future.withValue(_library);
		});
	}

	/**
		Loads an included MovieClip asset asynchronously

		```haxe
		Assets.loadMovieClip ("library:BouncingBall").onComplete (handleMovieClip);
		```

		@param	id 		The ID for the asset
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return		Returns a Future<MovieClip>
	**/
	public static function loadMovieClip(id:String):Future<MovieClip>
	{
		var promise = new Promise<MovieClip>();

		var libraryName = id.substring(0, id.indexOf(":"));
		var symbolName = id.substr(id.indexOf(":") + 1);
		var limeLibrary = getLibrary(libraryName);

		if (limeLibrary != null)
		{
			if ((limeLibrary is AssetLibrary))
			{
				var library:AssetLibrary = cast limeLibrary;

				if (library.exists(symbolName, cast AssetType.MOVIE_CLIP))
				{
					promise.completeWith(library.loadMovieClip(symbolName));
					return promise.future;
				}
			}

			promise.error("[Assets] There is no MovieClip asset with an ID of \"" + id + "\"");
		}
		else
		{
			promise.error("[Assets] There is no asset library named \"" + libraryName + "\"");
		}

		return promise.future;
	}

	/**
		Loads an included sound asset asynchronously

		```haxe
		Assets.loadSound ("sound.wav").onComplete (handleSound);
		```

		@param	id 		The ID or asset path for the asset
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return		Returns a Future<Sound>

		@see [Working with sound assets](https://books.openfl.org/openfl-developers-guide/working-with-sound/working-with-sound-assets.html)
	**/
	public static function loadSound(id:String, useCache:Null<Bool> = true):Future<Sound>
	{
		if (useCache == null) useCache = true;

		var promise = new Promise<Sound>();

		if (useCache && cache.enabled && cache.hasSound(id))
		{
			var sound = cache.getSound(id);

			if (isValidSound(sound))
			{
				promise.complete(sound);
				return promise.future;
			}
		}

		#if (js && html5)
		var future = LimeAssets.loadAudioBuffer(id, false);

		future.onComplete(function(buffer)
		{
			if (buffer != null)
			{
				var sound = Sound.fromAudioBuffer(buffer);

				if (useCache && cache.enabled)
				{
					cache.setSound(id, sound);
				}

				promise.complete(sound);
			}
			else
			{
				promise.error("[Assets] Could not load Sound \"" + id + "\"");
			}
		});

		future.onError(promise.error);

		future.onProgress(promise.progress);
		#else
		var work = Future.ofWork(function():Sound
		{
			var buffer = LimeAssets.getAudioBuffer(id, false);

			if (buffer != null)
			{
				return Sound.fromAudioBuffer(buffer);
			}

			return null;
		});

		work.onComplete(function(sound:Sound):Void
		{
			if (sound != null)
			{
				if (useCache && cache.enabled)
				{
					cache.setSound(id, sound);
				}

				promise.complete(sound);
			}
			else
			{
				promise.error("[Assets] Could not load Sound \"" + id + "\"");
			}
		});

		work.onError(promise.error);

		work.onProgress(promise.progress);
		#end

		return promise.future;
	}

	/**
		Loads an included music asset asynchronously

		```haxe
		Assets.loadMusic ("music.ogg").onComplete (handleMusic);
		```

		@param	id		The ID or asset path for the asset
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true). Only applies when falling back to `loadSound()`
		@return		Returns a Future<Sound>

		@see [Working with sound assets](https://books.openfl.org/openfl-developers-guide/working-with-sound/working-with-sound-assets.html)
	**/
	public static function loadMusic(id:String, useCache:Null<Bool> = true):Future<Sound>
	{
		#if lime_miniaudio
		return Future.ofWork(getMusic.bind(id, useCache));
		#else
		return loadSound(id, useCache);
		#end
	}

	/**
		Loads an included text asset asynchronously

		```haxe
		Assets.loadText ("text.txt").onComplete (handleString);
		```

		@param	id 		The ID or asset path for the asset
		@param	useCache		(Optional) Whether to allow use of the asset cache (Default: true)
		@return		Returns a Future<String>
	**/
	public static function loadText(id:String):Future<String>
	{
		return LimeAssets.loadText(id);
	}

	/**
		Registers an AssetLibrary binding for use with @:bind or Assets.bind
		@param	className		The class name to use for the binding
		@param	method		The AssetLibrary responsible for the binding
	**/
	public static function registerBinding(className:String, library:AssetLibrary):Void
	{
		libraryBindings.set(className, library);
	}

	/**
		Registers a new AssetLibrary with the Assets class
		@param	name		The name (prefix) to use for the library
		@param	library		An AssetLibrary instance to register
	**/
	public static function registerLibrary(name:String, library:AssetLibrary):Void
	{
		LimeAssets.registerLibrary(name, library);
	}

	public static function removeEventListener(type:String, listener:Dynamic, capture:Bool = false):Void
	{
		dispatcher.removeEventListener(type, listener, capture);
	}

	public static function unloadLibrary(name:String):Void
	{
		LimeAssets.unloadLibrary(name);
	}

	/**
		Unregisters an AssetLibrary binding for use with @:bind or Assets.bind
		@param	className		The class name to use for the binding
		@param	method		The AssetLibrary responsible for the binding
	**/
	public static function unregisterBinding(className:String, library:AssetLibrary):Void
	{
		if (libraryBindings.exists(className) && libraryBindings.get(className) == library)
		{
			libraryBindings.remove(className);
		}
	}

	// Event Handlers
	@:noCompletion private static function LimeAssets_onChange():Void
	{
		#if openfl_pool_events
		var changeEvent = Event.__pool.get();
		changeEvent.type = Event.CHANGE;
		#else
		var changeEvent = new Event(Event.CHANGE);
		#end

		dispatchEvent(changeEvent);

		#if openfl_pool_events
		Event.__pool.release(changeEvent);
		#end
	}
}
