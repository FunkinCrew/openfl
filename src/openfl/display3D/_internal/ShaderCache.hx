package openfl.display3D._internal;

import haxe.crypto.Md5;
import haxe.io.Bytes;
import lime.graphics.BGFXRenderContext;
import lime.graphics.bgfx.BGFXShaderType;
import lime.system.System;
import lime.utils.Log;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * Manage saving and reading compiled shaders binary
 * For faster compilation times
 *
 * !!! ONLY WORKS WITH BGFX !!!
 */
class ShaderCache
{
	public static inline var CACHE_VERSION:Int = 5;

	public static var enabled:Bool = #if openfl_no_shader_cache false #else true #end;

	@:noCompletion private static var __directory:Null<String> = null;

	/**
	 * Generate a special hash key for a shader stage
	 * @param bgfx The bgfx context used to build this shader
	 * @param vertexSource The original vertex shader source
	 * @param fragmentSource The original fragment shader source
	 * @param isVertex Wether the key is for the vertex stage
	 * @return a hash key `String` for this stage
	 */
	public static function getKey(bgfx:BGFXRenderContext, vertexSource:String, fragmentSource:String, isVertex:Bool):String
	{
		var renderer:Int = bgfx.getCaps().rendererType;
		return Md5.encode('$renderer|${isVertex ? "v" : "f"}|$vertexSource|$fragmentSource');
	}

	/**
	 * Get the compiled binary of a shader, from the disk if cached, otherwise by converting, compiling and saving it
	 * @param bgfx The bgfx context used to build this shader
	 * @param converter The converter of this shader
	 * @param vertexSource The vertex source
	 * @param fragmentSource The fragment source
	 * @param isVertex Wether to this compiles a vertex
	 * @param varyingDef The varying def for this shader from the `converter`
	 * @return the compiled shader `Bytes`, or `null` on failure
	 */
	public static function compileShader(bgfx:BGFXRenderContext, converter:ShaderCConverter, vertexSource:String, fragmentSource:String, isVertex:Bool,
			varyingDef:String):Null<Bytes>
	{
		var key = getKey(bgfx, vertexSource, fragmentSource, isVertex);
		var samplers = loadSamplers(key);
		var data = samplers != null ? load(key) : null;

		if (data != null)
		{
			for (name in samplers.keys())
				converter.samplersIDs.set(name, samplers.get(name));

			return data;
		}

		var converted = converter.convertShaderSource(isVertex ? vertexSource : fragmentSource, isVertex);
		data = bgfx.compileShaderString(isVertex ? BGFXShaderType.VERTEX : BGFXShaderType.FRAGMENT, converted, varyingDef);

		if (data != null) save(key, data, converter.samplersIDs);

		return data;
	}

	/**
	 * Compile the fragment and vertex of a shader into the cache if they aren't
	 * @param bgfx The bgfx context used to build this shader
	 * @param vertexSource The vertex source
	 * @param fragmentSource The fragment source
	 * @return `null` on success, otherwise the error message of the shader that failed
	 */
	public static function precompile(bgfx:BGFXRenderContext, vertexSource:String, fragmentSource:String):Null<String>
	{
		var converter = new ShaderCConverter();
		var varyingDef = converter.generateVaryingDef(vertexSource, fragmentSource);
		var error:Null<String> = null;

		if (compileShader(bgfx, converter, vertexSource, fragmentSource, true, varyingDef) == null)
		{
			error = 'vertex: ' + bgfx.getLastShaderMessage();
		}
		else if (compileShader(bgfx, converter, vertexSource, fragmentSource, false, varyingDef) == null)
		{
			error = 'fragment: ' + bgfx.getLastShaderMessage();
		}

		converter.dispose();

		return error;
	}

	/**
	 * Check if a compiled shader and its sampler slots are cached on disk
	 * @param key The hash key for this shader
	 * @return `true` if both the shader binary and its sampler slots exist on the disk, otherwise `false`
	 */
	public static function exists(key:String):Bool
	{
		#if sys
		if (!enabled) return false;

		var path = getCachePath(key);
		var samplersPath = getCachePath(key, "samplers");
		if (path == null || samplersPath == null) return false;

		try
		{
			return FileSystem.exists(path) && FileSystem.exists(samplersPath);
		}
		catch (e:Dynamic)
		{
			return false;
		}
		#else
		return false;
		#end
	}

	/**
	 * Load a compiled shader bytes from disk
	 * @param key The hash key for this shader
	 * @return the compiled shader `Bytes` if a shader is found on the disk, otherwise `null`
	 */
	public static function load(key:String):Null<Bytes>
	{
		#if sys
		if (!enabled) return null;

		var path = getCachePath(key);
		if (path == null) return null;

		try
		{
			if (!FileSystem.exists(path)) return null;

			var bytes = File.getBytes(path);

			if (bytes == null || bytes.length < 4) return null;

			var magic = bytes.getString(0, 3);
			if (magic != "VSH" && magic != "FSH" && magic != "CSH") return null;

			return bytes;
		}
		catch (e:Dynamic)
		{
			return null;
		}
		#else
		return null;
		#end
	}

	/**
	 * Load the sampler slots of a compiled shader from disk
	 * @param key The hash key for this shader
	 * @return a `Map` of sampler names to slots if found on the disk, otherwise `null`
	 */
	public static function loadSamplers(key:String):Null<Map<String, Int>>
	{
		#if sys
		if (!enabled) return null;

		var path = getCachePath(key, "samplers");
		if (path == null) return null;

		try
		{
			if (!FileSystem.exists(path)) return null;

			var samplers = new Map<String, Int>();

			for (line in File.getContent(path).split("\n"))
			{
				var parts = line.split(" ");
				if (parts.length != 2) continue;

				var slot:Null<Int> = Std.parseInt(parts[1]);
				if (slot == null) return null;

				samplers.set(parts[0], slot);
			}

			return samplers;
		}
		catch (e:Dynamic)
		{
			return null;
		}
		#else
		return null;
		#end
	}

	public static function save(key:String, bytes:Bytes, samplers:Map<String, Int>):Void
	{
		#if sys
		if (!enabled || bytes == null || bytes.length == 0) return;

		var path = getCachePath(key);
		var samplersPath = getCachePath(key, "samplers");
		if (path == null || samplersPath == null) return;

		try
		{
			File.saveBytes(path, bytes);
			File.saveContent(samplersPath, [for (name in samplers.keys()) '$name ${samplers.get(name)}'].join("\n"));
		}
		catch (e:Dynamic)
		{
			Log.warn('Could not write shader cache to $path: $e');
		}
		#end
	}

	public static dynamic function getCachePath(key:String, extension:String = "bin"):Null<String>
	{
		#if sys
		if (__directory == null)
		{
			try
			{
				var root = System.applicationStorageDirectory;

				if (root != null)
				{
					var cacheRoot = haxe.io.Path.join([root, "shader-cache"]);
					var directory = haxe.io.Path.join([cacheRoot, 'v$CACHE_VERSION']);
					FileSystem.createDirectory(directory);
					__directory = directory;
				}
			}
			catch (e:Dynamic)
			{
				Log.warn('Could not open shader cache directory: $e');
				__directory = null;
				return null;
			}
		}

		if (__directory == null) return null;

		return haxe.io.Path.join([__directory, '$key.$extension']);
		#else
		return null;
		#end
	}
}
