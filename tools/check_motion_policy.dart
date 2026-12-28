import '../lib/widgets/motion_policy.dart';
import '../lib/features/help/help_content.dart';
import '../lib/features/help/guide_catalog.dart';
void main(){
 var count=0;void check(bool ok,String label){if(!ok)throw StateError(label);count++;print('PASS $label');}
 check(motionAllowed(enabled:true,reducedBySystem:false),'Preferencia activa permite movimiento');
 check(!motionAllowed(enabled:false,reducedBySystem:false),'Preferencia desactivada gana');
 check(!motionAllowed(enabled:true,reducedBySystem:true),'Reducir movimiento del sistema tiene prioridad');
 check(!motionAllowed(enabled:false,reducedBySystem:true),'Ambas preferencias reducidas son compatibles');
 check(motionMilliseconds(false,220)==0,'Movimiento reducido sin espera decorativa');
 check(motionMilliseconds(true,120)==120,'Respuesta táctil breve');
 check(motionMilliseconds(true,180)==180,'Selección breve');
 check(motionMilliseconds(true,220)==220,'Entrada breve');
 check(motionMilliseconds(true,5000)==260,'Duración añadida nunca supera límite de política');
 check(motionMilliseconds(true,-10)==0,'Duración inválida se limita a cero');
 check(helpArticles.containsKey('appearance')&&guideCatalog.containsKey('appearance'),'Apariencia incluye manual y guía');
 check(helpEntryPaths['appearance']!.contains('Configuración'),'Ruta de ayuda accesible');
 final steps=guideCatalog['appearance']!;
 check(steps.map((s)=>s.target).toSet().length==steps.length,'Guía sin destinos duplicados');
 check(steps.any((s)=>s.target=='motion'),'Guía explica la preferencia de movimiento');
 print('$count MOTION CHECKS PASSED');
}
