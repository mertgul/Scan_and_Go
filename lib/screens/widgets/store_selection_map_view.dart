import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/store.dart';
import '../../services/geofence_service.dart';

class StoreSelectionMapView extends StatefulWidget {
  final List<Store> stores;
  final Position? currentPosition;
  final ValueChanged<Store> onEnterStore;
  final ValueChanged<Store> onOpenExternalMap;

  const StoreSelectionMapView({
    super.key,
    required this.stores,
    required this.currentPosition,
    required this.onEnterStore,
    required this.onOpenExternalMap,
  });

  @override
  State<StoreSelectionMapView> createState() => _StoreSelectionMapViewState();
}

class _StoreSelectionMapViewState extends State<StoreSelectionMapView> {
  GoogleMapController? _mapController;
  Store? _selectedStoreForSheet;

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _showStoreDetailsSheet(Store store) {
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(store.latitude, store.longitude), 16),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Set<Marker> markers = widget.stores.map((store) {
      return Marker(
        markerId: MarkerId(store.id),
        position: LatLng(store.latitude, store.longitude),
        infoWindow: InfoWindow(title: store.name, snippet: store.address),
        onTap: () {
          setState(() {
            _selectedStoreForSheet = store;
          });
          _showStoreDetailsSheet(store);
        },
      );
    }).toSet();

    final Set<Circle> circles = widget.stores.map((store) {
      return Circle(
        circleId: CircleId('${store.id}_geofence'),
        center: LatLng(store.latitude, store.longitude),
        radius: store.radiusInMeters,
        strokeWidth: 2,
        strokeColor: const Color(0xFF0ea5e9).withValues(alpha: 0.5),
        fillColor: const Color(0xFF0ea5e9).withValues(alpha: 0.15),
      );
    }).toSet();

    LatLng initialTarget = const LatLng(41.0082, 28.9784);
    if (widget.stores.isNotEmpty) {
      initialTarget = LatLng(widget.stores[0].latitude, widget.stores[0].longitude);
    }
    if (widget.currentPosition != null) {
      initialTarget = LatLng(widget.currentPosition!.latitude, widget.currentPosition!.longitude);
    }

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(target: initialTarget, zoom: 14),
          markers: markers,
          circles: circles,
          myLocationEnabled: widget.currentPosition != null,
          myLocationButtonEnabled: widget.currentPosition != null,
          mapType: MapType.normal,
          onMapCreated: (controller) {
            _mapController = controller;
          },
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF0ea5e9).withValues(alpha: 0.5), width: 1),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFF0ea5e9), size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Harita yüklenmezse şubeyi listeden dış haritada açabilirsiniz.',
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_selectedStoreForSheet != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: _buildStoreMapCard(_selectedStoreForSheet!),
          ),
      ],
    );
  }

  Widget _buildStoreMapCard(Store store) {
    double? distance;
    if (widget.currentPosition != null) {
      distance = GeofenceService.getDistanceToStore(widget.currentPosition!, store);
    }
    final bool isNearby = distance != null && distance <= store.radiusInMeters;

    return Card(
      color: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 8,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    store.name,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                  onPressed: () {
                    setState(() {
                      _selectedStoreForSheet = null;
                    });
                  },
                ),
              ],
            ),
            Text(
              store.address,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isNearby ? const Color(0xFF0F766E) : const Color(0xFF475569),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => widget.onEnterStore(store),
                    child: Text(
                      isNearby ? 'Alışverişe Başla' : 'Katalog Olarak İncele',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0ea5e9),
                      side: const BorderSide(color: Color(0xFF0ea5e9)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.navigation, size: 14),
                    label: const Text(
                      'Yol Tarifi',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => widget.onOpenExternalMap(store),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
